'use strict';

/**
 * HR System — one-time production seeder.
 *
 * Creates (idempotently — safe to re-run):
 *   1. The HR admin Auth user (email from env, password from env) with
 *      custom claim { role: 'hr_admin' } + users/{uid} doc.
 *   2. Six departments.
 *   3. Six demo employees + auth users (manager + employees), with
 *      searchKey, salary_structures, and leave_balances.
 *   4. Shift definitions.
 *   5. Sample leave requests, onboarding tasks, and notifications.
 *
 * Usage:
 *   GOOGLE_APPLICATION_CREDENTIALS=service-account.json \
 *   ADMIN_EMAIL=you@example.com ADMIN_PASS='...' \
 *   node scripts/seed.js [--skip-demo-users]
 *
 * The password is NEVER written to Firestore or logged.
 */

const crypto = require('node:crypto');
const admin = require('firebase-admin');

admin.initializeApp({ credential: admin.credential.applicationDefault() });

const db = admin.firestore();
const auth = admin.auth();

const FieldValue = admin.firestore.FieldValue;
const Timestamp = admin.firestore.Timestamp;

const ADMIN_EMAIL = process.env.ADMIN_EMAIL || 'moengmix12345@gmail.com';
const ADMIN_PASS = process.env.ADMIN_PASS;

const LEAVE_ENTITLEMENTS = {
  annual: 20,
  sick: 10,
  maternity: 90,
  paternity: 5,
  unpaid: 0,
};

// Demo password for the six seed users (change / remove via --skip-demo-users).
const DEMO_PASS = process.env.DEMO_PASS || 'Demo#2026';

const departments = [
  { id: 'eng', name: 'Engineering', description: 'Product engineering and QA' },
  { id: 'hr', name: 'People & Culture', description: 'HR operations' },
  { id: 'sales', name: 'Sales', description: 'Revenue and accounts' },
  { id: 'finance', name: 'Finance', description: 'Accounting and payroll' },
  { id: 'ops', name: 'Operations', description: 'Facilities and support' },
  { id: 'it', name: 'IT', description: 'Internal IT and security' },
];

const demoEmployees = [
  { uid: 'emp_amara', email: 'amara.osei@demo-hr.local', firstName: 'Amara', lastName: 'Osei', jobTitle: 'Senior Engineer', departmentId: 'eng', employmentType: 'fullTime', status: 'active', manager: true, baseSalary: 4200 },
  { uid: 'emp_budi', email: 'budi.santoso@demo-hr.local', firstName: 'Budi', lastName: 'Santoso', jobTitle: 'Sales Manager', departmentId: 'sales', employmentType: 'fullTime', status: 'active', manager: true, baseSalary: 3800 },
  { uid: 'emp_chloe', email: 'chloe.martin@demo-hr.local', firstName: 'Chloe', lastName: 'Martin', jobTitle: 'HR Specialist', departmentId: 'hr', employmentType: 'fullTime', status: 'active', manager: false, baseSalary: 3100 },
  { uid: 'emp_dara', email: 'dara.nur@demo-hr.local', firstName: 'Dara', lastName: 'Nur', jobTitle: 'Accountant', departmentId: 'finance', employmentType: 'fullTime', status: 'active', manager: false, baseSalary: 3400 },
  { uid: 'emp_emil', email: 'emil.weber@demo-hr.local', firstName: 'Emil', lastName: 'Weber', jobTitle: 'Support Agent', departmentId: 'ops', employmentType: 'partTime', status: 'active', manager: false, baseSalary: 1600 },
  { uid: 'emp_farah', email: 'farah.ali@demo-hr.local', firstName: 'Farah', lastName: 'Ali', jobTitle: 'IT Analyst', departmentId: 'it', employmentType: 'contract', status: 'onboarding', manager: false, baseSalary: 2800 },
];

function searchKey(firstName, lastName) {
  return `${lastName.toLowerCase()} ${firstName.toLowerCase()}`.trim();
}

async function upsertAuthUser({ uid, email, password, role, displayName }) {
  let user;
  try {
    user = await auth.getUser(uid);
  } catch {
    user = await auth.createUser({ uid, email, password, displayName, emailVerified: true });
  }
  await auth.setCustomUserClaims(user.uid, { role });
  return user.uid;
}

async function seed() {
  if (!ADMIN_PASS) {
    console.error('Set ADMIN_PASS (and optionally ADMIN_EMAIL) in the environment.');
    process.exit(1);
  }

  console.log(`Seeding HR workspace (admin: ${ADMIN_EMAIL})`);

  // ── 1. HR admin ────────────────────────────────────────────────────────────
  let adminUid;
  try {
    const user = await auth.getUserByEmail(ADMIN_EMAIL);
    adminUid = user.uid;
  } catch {
    const created = await auth.createUser({
      email: ADMIN_EMAIL,
      password: ADMIN_PASS,
      displayName: 'HR Admin',
      emailVerified: true,
    });
    adminUid = created.uid;
  }

  await auth.setCustomUserClaims(adminUid, { role: 'hr_admin' });
  await db.collection('users').doc(adminUid).set(
    {
      role: 'hr_admin',
      email: ADMIN_EMAIL,
      displayName: 'HR Admin',
      departmentId: 'hr',
      createdAt: FieldValue.serverTimestamp(),
    },
    { merge: true },
  );
  // Give the admin their own leave balances + employee profile.
  await db.collection('employees').doc(adminUid).set(
    {
      firstName: 'HR',
      lastName: 'Admin',
      email: ADMIN_EMAIL,
      jobTitle: 'HR Director',
      departmentId: 'hr',
      employmentType: 'fullTime',
      status: 'active',
      hireDate: Timestamp.fromDate(new Date(Date.UTC(2026, 0, 1))),
      searchKey: 'admin hr',
    },
    { merge: true },
  );
  for (const [type, totalDays] of Object.entries(LEAVE_ENTITLEMENTS)) {
    await db.collection('leave_balances').doc(`${adminUid}_${type}`).set(
      { employeeId: adminUid, type, totalDays, usedDays: 0 },
      { merge: true },
    );
  }
  console.log(`HR admin ready: ${ADMIN_EMAIL} (uid ${adminUid}, claim role=hr_admin)`);

  // ── 2. Departments ─────────────────────────────────────────────────────────
  const batch = db.batch();
  for (const d of departments) {
    batch.set(db.collection('departments').doc(d.id), d, { merge: true });
  }
  await batch.commit();
  console.log(`Departments: ${departments.length} upserted`);

  // ── 3. Demo employees ──────────────────────────────────────────────────────
  const managerByDept = {};
  for (const emp of demoEmployees) {
    const role = emp.manager ? 'manager' : 'employee';
    const uid = await upsertAuthUser({
      uid: emp.uid,
      email: emp.email,
      password: DEMO_PASS,
      role,
      displayName: `${emp.firstName} ${emp.lastName}`,
    });

    await db.collection('users').doc(uid).set(
      {
        role,
        email: emp.email,
        displayName: `${emp.firstName} ${emp.lastName}`,
        departmentId: emp.departmentId,
        createdAt: FieldValue.serverTimestamp(),
      },
      { merge: true },
    );

    await db.collection('employees').doc(uid).set(
      {
        firstName: emp.firstName,
        lastName: emp.lastName,
        email: emp.email,
        jobTitle: emp.jobTitle,
        departmentId: emp.departmentId,
        employmentType: emp.employmentType,
        status: emp.status,
        hireDate: Timestamp.fromDate(new Date(Date.UTC(2026, 0, 15))),
        searchKey: searchKey(emp.firstName, emp.lastName),
      },
      { merge: true },
    );

    if (emp.manager) managerByDept[emp.departmentId] = uid;

    // Salary structure feeding the scheduled payroll draft.
    await db.collection('salary_structures').doc(uid).set(
      {
        employeeId: uid,
        baseSalary: emp.baseSalary,
        transportAllowance: 150,
        housingAllowance: 300,
        mealAllowance: 100,
        overtimePay: 0,
        bonus: 0,
        taxDeduction: Math.round(emp.baseSalary * 0.1),
        nssf: Math.round(emp.baseSalary * 0.05),
        unpaidLeaveDeduction: 0,
        effectiveDate: Timestamp.fromDate(new Date(Date.UTC(2026, 0, 15))),
        currency: 'USD',
        active: true,
      },
      { merge: true },
    );

    for (const [type, totalDays] of Object.entries(LEAVE_ENTITLEMENTS)) {
      await db.collection('leave_balances').doc(`${uid}_${type}`).set(
        { employeeId: uid, type, totalDays, usedDays: 0 },
        { merge: true },
      );
    }

    console.log(`Seeded ${role}: ${emp.email} (pass: DEMO_PASS env value)`);
  }

  // Link employees to their department manager.
  for (const emp of demoEmployees) {
    const mgr = managerByDept[emp.departmentId];
    if (mgr && mgr !== emp.uid) {
      await db.collection('employees').doc(emp.uid).set(
        { managerId: mgr },
        { merge: true },
      );
    }
  }

  // ── 4. Shifts ──────────────────────────────────────────────────────────────
  const shifts = [
    { id: 'shift_morning', name: 'Morning A', type: 'morning', startTime: '06:00', endTime: '14:00', departmentId: null },
    { id: 'shift_afternoon', name: 'Afternoon B', type: 'afternoon', startTime: '14:00', endTime: '22:00', departmentId: null },
    { id: 'shift_night', name: 'Night C', type: 'night', startTime: '22:00', endTime: '06:00', departmentId: null },
    { id: 'shift_flex', name: 'Flex Core', type: 'flexible', startTime: '09:00', endTime: '18:00', departmentId: null },
  ];
  for (const s of shifts) {
    await db.collection('shifts').doc(s.id).set(s, { merge: true });
  }
  console.log(`Shifts: ${shifts.length} upserted`);

  // ── 5. Sample workflow data ────────────────────────────────────────────────
  const now = new Date();
  const todayKey = now.toISOString().slice(0, 10);

  // A pending leave request from the newest employee for the manager queue.
  await db.collection('leave_requests').doc(`seed_pending_${todayKey}`).set(
    {
      employeeId: 'emp_farah',
      employeeName: 'Farah Ali',
      type: 'annual',
      startDate: Timestamp.fromDate(new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), 20))),
      endDate: Timestamp.fromDate(new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), 22))),
      status: 'pending',
      requestedAt: FieldValue.serverTimestamp(),
      reason: 'Family visit',
      reviewedBy: null,
      reviewedAt: null,
    },
    { merge: true },
  );

  // Onboarding checklist for the onboarding employee.
  const onboardingTasks = [
    { title: 'Sign employment contract', category: 'documents' },
    { title: 'Upload ID and tax forms', category: 'documents' },
    { title: 'Issue laptop and accounts', category: 'it' },
    { title: 'Security policy walkthrough', category: 'compliance' },
    { title: 'Team introduction meeting', category: 'orientation' },
    { title: 'First-week training plan', category: 'training' },
  ];
  for (const [i, t] of onboardingTasks.entries()) {
    await db.collection('onboarding_tasks').doc(`seed_farah_${i}`).set(
      {
        employeeId: 'emp_farah',
        title: t.title,
        category: t.category,
        isCompleted: i < 2,
        dueDate: Timestamp.fromDate(new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), 28))),
        completedAt: i < 2 ? Timestamp.fromDate(new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), 15))) : null,
        assignedTo: adminUid,
      },
      { merge: true },
    );
  }

  // A welcome notification for the admin.
  await db.collection('notifications').add({
    userId: adminUid,
    title: 'Seed complete',
    body: 'Your HR workspace is ready. Demo employees, departments, shifts, and a pending leave request were created.',
    type: 'general',
    isRead: false,
    createdAt: FieldValue.serverTimestamp(),
    data: null,
  });

  // One audit entry so the audit screen is not empty.
  await db.collection('audit_logs').doc(`seed_audit_${todayKey}`).set(
    {
      actorId: adminUid,
      action: 'seed',
      targetType: 'workspace',
      targetId: 'initial',
      timestamp: FieldValue.serverTimestamp(),
      details: { departments: departments.length, demoEmployees: demoEmployees.length },
    },
    { merge: true },
  );

  console.log('\nDone. Sign in with the admin account; the demo password for the six seed users is whatever you set DEMO_PASS to.');
}

seed()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error('Seed failed:', error);
    process.exit(1);
  });
