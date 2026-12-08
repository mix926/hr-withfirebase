'use strict';

/**
 * HR System — Cloud Functions.
 *
 * Triggers:
 *  - onUserCreated          auth.user().onCreate
 *  - setUserRole            callable (hr_admin only)
 *  - onLeaveRequestCreated  firestore leave_requests onCreate (balance guard)
 *  - onLeaveStatusChanged   firestore leave_requests onUpdate (notify + audit)
 *  - onExpenseReviewed      firestore expense_claims onUpdate (notify)
 *  - generatePayrollDraft   pubsub schedule, monthly
 */

const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { onUserCreated: onUserCreatedTrigger } = require('firebase-functions/v2/auth');
const { onDocumentCreated, onDocumentUpdated } = require('firebase-functions/v2/firestore');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const logger = require('firebase-functions/logger');

const admin = require('firebase-admin');
const {
  LEAVE_ENTITLEMENTS,
  hasSufficientBalance,
  computePay,
  previousPeriod,
  payrollDocId,
  isValidRole,
} = require('./domain');

admin.initializeApp();
const db = admin.firestore();
const auth = admin.auth();

const FieldValue = admin.firestore.FieldValue;
const Timestamp = admin.firestore.Timestamp;

// ── Shared helpers ────────────────────────────────────────────────────────────

/** Effective role of an auth context: custom claim, then users doc, then employee. */
async function effectiveRole(uid) {
  const user = await auth.getUser(uid);
  const claimed = user.customClaims && user.customClaims.role;
  if (claimed) return claimed;
  const doc = await db.collection('users').doc(uid).get();
  if (doc.exists) return doc.data().role || 'employee';
  return 'employee';
}

async function notify({ userId, title, body, type, data }) {
  await db.collection('notifications').add({
    userId,
    title,
    body,
    type: type || 'general',
    isRead: false,
    createdAt: FieldValue.serverTimestamp(),
    data: data || null,
  });
}

async function writeAudit({ actorId, action, targetType, targetId, details }) {
  await db.collection('audit_logs').add({
    actorId,
    action,
    targetType,
    targetId,
    timestamp: FieldValue.serverTimestamp(),
    details: details || null,
  });
}

// ── 1. New-user provisioning ─────────────────────────────────────────────────

exports.onUserCreated = onUserCreatedTrigger((event) => {
  const user = event.data;
  logger.info('provisioning new user', { uid: user.uid, email: user.email });

  const batch = db.batch();

  batch.set(
    db.collection('users').doc(user.uid),
    {
      role: 'employee',
      email: user.email || null,
      displayName: user.displayName || null,
      createdAt: FieldValue.serverTimestamp(),
    },
    { merge: true },
  );

  for (const [type, totalDays] of Object.entries(LEAVE_ENTITLEMENTS)) {
    batch.set(
      db.collection('leave_balances').doc(`${user.uid}_${type}`),
      { employeeId: user.uid, type, totalDays, usedDays: 0 },
      { merge: true },
    );
  }

  return batch.commit();
});

// ── 2. Role management (callable, hr_admin only) ─────────────────────────────

exports.setUserRole = onCall(async (request) => {
  const callerUid = request.auth && request.auth.uid;
  if (!callerUid) {
    throw new HttpsError('unauthenticated', 'Sign in first.');
  }

  const callerRole = request.auth.token.role || (await effectiveRole(callerUid));
  if (callerRole !== 'hr_admin') {
    throw new HttpsError('permission-denied', 'Only HR admins may change roles.');
  }

  const { uid, role } = request.data || {};
  if (!uid || !isValidRole(role)) {
    throw new HttpsError(
      'invalid-argument',
      `Expected { uid, role } with role in [hr_admin, manager, employee].`,
    );
  }

  // Elevating someone else to hr_admin is a two-admin operation — an
  // hr_admin may promote to manager/employee only.
  if (role === 'hr_admin' && uid !== callerUid) {
    const target = await auth.getUser(uid);
    if ((target.customClaims && target.customClaims.role) !== 'hr_admin') {
      throw new HttpsError(
        'permission-denied',
        'Promoting another user to hr_admin must be done from the Firebase console.',
      );
    }
  }

  await auth.setCustomUserClaims(uid, { role });
  await db.collection('users').doc(uid).set({ role }, { merge: true });

  await writeAudit({
    actorId: callerUid,
    action: 'role_changed',
    targetType: 'user',
    targetId: uid,
    details: { newRole: role },
  });

  // Token claims refresh on next sign-in / token refresh.
  return { ok: true, uid, role };
});

// ── 3. Leave request: server-side balance guard ──────────────────────────────

exports.onLeaveRequestCreated = onDocumentCreated(
  { document: 'leave_requests/{requestId}' },
  async (event) => {
    const snap = event.data;
    if (!snap) return null;
    const req = snap.data();
    const requestId = event.params.requestId;

    const balanceRef = db
      .collection('leave_balances')
      .doc(`${req.employeeId}_${req.type}`);
    const balanceSnap = await balanceRef.get();
    const balance = balanceSnap.data() || {
      employeeId: req.employeeId,
      type: req.type,
      totalDays: LEAVE_ENTITLEMENTS[req.type] ?? 0,
      usedDays: 0,
    };

    const sufficient = hasSufficientBalance({
      type: req.type,
      totalDays: balance.totalDays,
      usedDays: balance.usedDays,
      startDate: req.startDate,
      endDate: req.endDate,
    });

    if (sufficient) return null;

    logger.warn('auto-rejected leave request (insufficient balance)', {
      requestId,
      employeeId: req.employeeId,
    });

    await snap.ref.update({
      status: 'rejected',
      reviewedBy: 'system',
      reviewedAt: FieldValue.serverTimestamp(),
      reason: (req.reason || '') +
        ' [system: insufficient leave balance at submission]',
    });

    await notify({
      userId: req.employeeId,
      title: 'Leave request auto-rejected',
      body: 'Your request exceeded your remaining balance for this leave type.',
      type: 'leaveRejected',
      data: { leaveRequestId: requestId },
    });

    return null;
  },
);

// ── 4. Leave review outcome: notification + audit ────────────────────────────

exports.onLeaveStatusChanged = onDocumentUpdated(
  { document: 'leave_requests/{requestId}' },
  async (event) => {
    const before = event.data.before.data();
    const after = event.data.after.data();
    if (!before || !after) return null;
    if (before.status === after.status) return null;

    // Only interested in pending → approved | rejected.
    if (before.status !== 'pending' || !['approved', 'rejected'].includes(after.status)) {
      return null;
    }

    await notify({
      userId: after.employeeId,
      title: after.status === 'approved' ? 'Leave approved' : 'Leave rejected',
      body:
        after.status === 'approved'
          ? 'Your leave request has been approved.'
          : 'Your leave request has been rejected.',
      type: after.status === 'approved' ? 'leaveApproved' : 'leaveRejected',
      data: { leaveRequestId: event.params.requestId },
    });

    await writeAudit({
      actorId: after.reviewedBy || 'system',
      action: `leave_${after.status}`,
      targetType: 'leave_request',
      targetId: event.params.requestId,
      details: { employeeId: after.employeeId, type: after.type },
    });

    return null;
  },
);

// ── 5. Expense review outcome: notification ──────────────────────────────────

exports.onExpenseReviewed = onDocumentUpdated(
  { document: 'expense_claims/{claimId}' },
  async (event) => {
    const before = event.data.before.data();
    const after = event.data.after.data();
    if (!before || !after) return null;
    if (before.status === after.status) return null;
    if (!['approved', 'rejected'].includes(after.status)) return null;

    await notify({
      userId: after.employeeId,
      title: after.status === 'approved' ? 'Expense approved' : 'Expense rejected',
      body: `Your claim "${after.title}" has been ${after.status}.`,
      type: after.status === 'approved' ? 'expenseApproved' : 'general',
      data: { claimId: event.params.claimId },
    });

    return null;
  },
);

// ── 6. Scheduled monthly payroll draft ────────────────────────────────────────

exports.generatePayrollDraft = onSchedule(
  {
    schedule: '30 0 1 * *',
    timeZone: 'Etc/UTC',
    region: 'us-central1',
  },
  async (event) => {
    const now = new Date();
    const { year, month } = previousPeriod(now.getUTCFullYear(), now.getUTCMonth() + 1);

    const salaries = await db
      .collection('salary_structures')
      .where('active', '==', true)
      .get();

    if (salaries.empty) {
      logger.info('no active salary structures; payroll draft skipped');
      return null;
    }

    const created = [];
    for (const doc of salaries.docs) {
      const salary = { ...doc.data(), employeeId: doc.id };

      // Skip inactive / terminated employees.
      const employeeSnap = await db.collection('employees').doc(doc.id).get();
      const employee = employeeSnap.data();
      if (!employeeSnap.exists || employee.status !== 'active') continue;

      const recordId = payrollDocId(doc.id, year, month);
      const recordRef = db.collection('payroll_records').doc(recordId);

      // Idempotency: never overwrite an existing (possibly finalized) record.
      const existing = await recordRef.get();
      if (existing.exists) continue;

      const { gross, net } = computePay(salary);

      await recordRef.set({
        employeeId: doc.id,
        employeeName:
          `${employee.firstName || ''} ${employee.lastName || ''}`.trim() ||
          employee.email ||
          doc.id,
        month,
        year,
        salaryStructure: {
          id: recordId,
          employeeId: doc.id,
          baseSalary: salary.baseSalary || 0,
          transportAllowance: salary.transportAllowance || 0,
          housingAllowance: salary.housingAllowance || 0,
          mealAllowance: salary.mealAllowance || 0,
          overtimePay: salary.overtimePay || 0,
          bonus: salary.bonus || 0,
          taxDeduction: salary.taxDeduction || 0,
          nssf: salary.nssf || 0,
          unpaidLeaveDeduction: salary.unpaidLeaveDeduction || 0,
          effectiveDate: salary.effectiveDate
            ? new Timestamp(Math.floor(new Date(salary.effectiveDate).getTime() / 1000), 0)
            : FieldValue.serverTimestamp(),
          currency: salary.currency || 'USD',
        },
        generatedAt: FieldValue.serverTimestamp(),
        status: 'draft',
        gross,
        net,
      });

      created.push(doc.id);
    }

    if (created.length > 0) {
      const admins = await db
        .collection('users')
        .where('role', '==', 'hr_admin')
        .get();
      for (const adminDoc of admins.docs) {
        await notify({
          userId: adminDoc.id,
          title: 'Payroll draft ready',
          body: `${created.length} draft payslip(s) generated for ${year}-${String(month).padStart(2, '0')}. Review and finalize.`,
          type: 'general',
          data: { year, month },
        });
      }
    }

    logger.info('payroll draft complete', { year, month, created: created.length });
    return null;
  },
);
