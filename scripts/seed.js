/**
 * HR System — Firestore Seed Script
 *
 * Populates ALL 14 collections so they appear in the Firebase console.
 * Safe to re-run: every write uses set({ merge: true }) or set() with a
 * deterministic ID, so duplicates are overwritten, not stacked.
 *
 * Usage:
 *   cd scripts && npm install
 *   GOOGLE_APPLICATION_CREDENTIALS=service-account.json node seed.js
 *
 * Optional env vars:
 *   ADMIN_UID   — if set, also writes the users/{uid} doc for your admin account
 */

const admin = require('firebase-admin');

admin.initializeApp({
  credential: admin.credential.applicationDefault(),
});

const db = admin.firestore();
const FieldValue = admin.firestore.FieldValue;
const Timestamp = admin.firestore.Timestamp;

function ts(date) {
  return Timestamp.fromDate(new Date(date));
}

function daysAgo(n) {
  const d = new Date();
  d.setDate(d.getDate() - n);
  return d;
}

function daysFromNow(n) {
  const d = new Date();
  d.setDate(d.getDate() + n);
  return d;
}

// ─── IDs ────────────────────────────────────────────────────────────────────

const ADMIN_UID = process.env.ADMIN_UID || 'admin-uid-seed';

const EMP = {
  alice:   'emp-alice-001',
  bob:     'emp-bob-002',
  carol:   'emp-carol-003',
  david:   'emp-david-004',
  eve:     'emp-eve-005',
  frank:   'emp-frank-006',
};

const DEPT = {
  engineering: 'dept-engineering',
  hr:          'dept-hr',
  finance:     'dept-finance',
  marketing:   'dept-marketing',
};

const SHIFT = {
  morning:   'shift-morning',
  afternoon: 'shift-afternoon',
  night:     'shift-night',
};

// ─── Seed functions ──────────────────────────────────────────────────────────

async function seedUsers() {
  console.log('  → users');
  const users = [
    {
      uid: ADMIN_UID,
      data: {
        displayName: 'HR Admin',
        email: 'admin@hrapp.com',
        role: 'hr_admin',
        departmentId: DEPT.hr,
        createdAt: ts(daysAgo(180)),
      },
    },
    {
      uid: EMP.alice,
      data: {
        displayName: 'Alice Johnson',
        email: 'alice@hrapp.com',
        role: 'manager',
        departmentId: DEPT.engineering,
        createdAt: ts(daysAgo(365)),
      },
    },
    {
      uid: EMP.bob,
      data: {
        displayName: 'Bob Smith',
        email: 'bob@hrapp.com',
        role: 'employee',
        departmentId: DEPT.engineering,
        createdAt: ts(daysAgo(300)),
      },
    },
    {
      uid: EMP.carol,
      data: {
        displayName: 'Carol White',
        email: 'carol@hrapp.com',
        role: 'employee',
        departmentId: DEPT.finance,
        createdAt: ts(daysAgo(200)),
      },
    },
    {
      uid: EMP.david,
      data: {
        displayName: 'David Lee',
        email: 'david@hrapp.com',
        role: 'manager',
        departmentId: DEPT.finance,
        createdAt: ts(daysAgo(400)),
      },
    },
    {
      uid: EMP.eve,
      data: {
        displayName: 'Eve Martinez',
        email: 'eve@hrapp.com',
        role: 'employee',
        departmentId: DEPT.marketing,
        createdAt: ts(daysAgo(150)),
      },
    },
    {
      uid: EMP.frank,
      data: {
        displayName: 'Frank Brown',
        email: 'frank@hrapp.com',
        role: 'employee',
        departmentId: DEPT.engineering,
        createdAt: ts(daysAgo(90)),
      },
    },
  ];

  const batch = db.batch();
  for (const u of users) {
    batch.set(db.collection('users').doc(u.uid), u.data, { merge: true });
  }
  await batch.commit();
}

async function seedDepartments() {
  console.log('  → departments');
  const departments = [
    { id: DEPT.engineering, name: 'Engineering',  description: 'Product development and infrastructure', headCount: 3 },
    { id: DEPT.hr,          name: 'Human Resources', description: 'People operations and culture', headCount: 1 },
    { id: DEPT.finance,     name: 'Finance',      description: 'Accounting, payroll and budgets', headCount: 2 },
    { id: DEPT.marketing,   name: 'Marketing',    description: 'Brand, growth and communications', headCount: 1 },
  ];

  const batch = db.batch();
  for (const d of departments) {
    const { id, ...data } = d;
    batch.set(db.collection('departments').doc(id), data, { merge: true });
  }
  await batch.commit();
}

async function seedEmployees() {
  console.log('  → employees');
  const employees = [
    {
      id: EMP.alice,
      firstName: 'Alice', lastName: 'Johnson',
      email: 'alice@hrapp.com', jobTitle: 'Engineering Manager',
      departmentId: DEPT.engineering, employmentType: 'fullTime',
      status: 'active', hireDate: ts(daysAgo(365)),
      managerId: null, photoUrl: null,
      searchKey: 'johnson alice',
    },
    {
      id: EMP.bob,
      firstName: 'Bob', lastName: 'Smith',
      email: 'bob@hrapp.com', jobTitle: 'Senior Software Engineer',
      departmentId: DEPT.engineering, employmentType: 'fullTime',
      status: 'active', hireDate: ts(daysAgo(300)),
      managerId: EMP.alice, photoUrl: null,
      searchKey: 'smith bob',
    },
    {
      id: EMP.carol,
      firstName: 'Carol', lastName: 'White',
      email: 'carol@hrapp.com', jobTitle: 'Financial Analyst',
      departmentId: DEPT.finance, employmentType: 'fullTime',
      status: 'onLeave', hireDate: ts(daysAgo(200)),
      managerId: EMP.david, photoUrl: null,
      searchKey: 'white carol',
    },
    {
      id: EMP.david,
      firstName: 'David', lastName: 'Lee',
      email: 'david@hrapp.com', jobTitle: 'Finance Manager',
      departmentId: DEPT.finance, employmentType: 'fullTime',
      status: 'active', hireDate: ts(daysAgo(400)),
      managerId: null, photoUrl: null,
      searchKey: 'lee david',
    },
    {
      id: EMP.eve,
      firstName: 'Eve', lastName: 'Martinez',
      email: 'eve@hrapp.com', jobTitle: 'Marketing Specialist',
      departmentId: DEPT.marketing, employmentType: 'contract',
      status: 'active', hireDate: ts(daysAgo(150)),
      managerId: null, photoUrl: null,
      searchKey: 'martinez eve',
    },
    {
      id: EMP.frank,
      firstName: 'Frank', lastName: 'Brown',
      email: 'frank@hrapp.com', jobTitle: 'Junior Developer',
      departmentId: DEPT.engineering, employmentType: 'probation',
      status: 'active', hireDate: ts(daysAgo(30)),
      managerId: EMP.alice, photoUrl: null,
      searchKey: 'brown frank',
    },
  ];

  const batch = db.batch();
  for (const e of employees) {
    const { id, ...data } = e;
    batch.set(db.collection('employees').doc(id), data, { merge: true });
  }
  await batch.commit();
}

async function seedLeave() {
  console.log('  → leave_requests + leave_balances');

  // leave_balances — one doc per employee per leave type
  const balances = [];
  const empIds = Object.values(EMP);
  const types = ['annual', 'sick', 'maternity', 'paternity', 'unpaid'];
  const totals = { annual: 15, sick: 10, maternity: 90, paternity: 5, unpaid: 30 };
  for (const empId of empIds) {
    for (const type of types) {
      balances.push({
        id: `${empId}_${type}`,
        employeeId: empId,
        type,
        totalDays: totals[type],
        usedDays: type === 'annual' ? 3 : 0,
      });
    }
  }

  const batchB = db.batch();
  for (const b of balances) {
    const { id, ...data } = b;
    batchB.set(db.collection('leave_balances').doc(id), data, { merge: true });
  }
  await batchB.commit();

  // leave_requests
  const requests = [
    {
      id: 'lr-001',
      employeeId: EMP.bob, employeeName: 'Bob Smith',
      type: 'annual',
      startDate: ts(daysFromNow(5)), endDate: ts(daysFromNow(7)),
      status: 'pending', requestedAt: ts(daysAgo(1)),
      reason: 'Family vacation', reviewedBy: null, reviewedAt: null,
    },
    {
      id: 'lr-002',
      employeeId: EMP.carol, employeeName: 'Carol White',
      type: 'sick',
      startDate: ts(daysAgo(5)), endDate: ts(daysAgo(3)),
      status: 'approved', requestedAt: ts(daysAgo(6)),
      reason: 'Medical appointment',
      reviewedBy: ADMIN_UID, reviewedAt: ts(daysAgo(5)),
    },
    {
      id: 'lr-003',
      employeeId: EMP.eve, employeeName: 'Eve Martinez',
      type: 'annual',
      startDate: ts(daysFromNow(10)), endDate: ts(daysFromNow(12)),
      status: 'pending', requestedAt: ts(daysAgo(2)),
      reason: 'Personal time off', reviewedBy: null, reviewedAt: null,
    },
    {
      id: 'lr-004',
      employeeId: EMP.frank, employeeName: 'Frank Brown',
      type: 'sick',
      startDate: ts(daysAgo(2)), endDate: ts(daysAgo(2)),
      status: 'rejected', requestedAt: ts(daysAgo(3)),
      reason: 'Not feeling well',
      reviewedBy: ADMIN_UID, reviewedAt: ts(daysAgo(2)),
    },
  ];

  const batchR = db.batch();
  for (const r of requests) {
    const { id, ...data } = r;
    batchR.set(db.collection('leave_requests').doc(id), data, { merge: true });
  }
  await batchR.commit();
}

async function seedAttendance() {
  console.log('  → attendance_logs');
  const logs = [];
  const empIds = [EMP.alice, EMP.bob, EMP.david, EMP.eve, EMP.frank];

  for (let i = 7; i >= 0; i--) {
    const day = daysAgo(i);
    const dateStr = day.toISOString().split('T')[0];
    if (day.getDay() === 0 || day.getDay() === 6) continue; // skip weekends

    for (const empId of empIds) {
      const clockIn = new Date(day);
      clockIn.setHours(8, 30 + Math.floor(Math.random() * 30), 0, 0);
      const clockOut = new Date(day);
      clockOut.setHours(17, 30 + Math.floor(Math.random() * 30), 0, 0);

      logs.push({
        id: `${empId}_${dateStr}`,
        employeeId: empId,
        date: ts(new Date(day.getFullYear(), day.getMonth(), day.getDate())),
        clockIn: ts(clockIn),
        clockOut: i === 0 ? null : ts(clockOut), // today: still clocked in
        note: null,
      });
    }
  }

  // Write in batches of 400
  for (let i = 0; i < logs.length; i += 400) {
    const batch = db.batch();
    for (const l of logs.slice(i, i + 400)) {
      const { id, ...data } = l;
      batch.set(db.collection('attendance_logs').doc(id), data, { merge: true });
    }
    await batch.commit();
  }
}

async function seedPayroll() {
  console.log('  → payroll_records');
  const empList = [
    { id: EMP.alice, name: 'Alice Johnson', base: 5000 },
    { id: EMP.bob,   name: 'Bob Smith',     base: 4000 },
    { id: EMP.carol, name: 'Carol White',   base: 3800 },
    { id: EMP.david, name: 'David Lee',     base: 4500 },
    { id: EMP.eve,   name: 'Eve Martinez',  base: 3200 },
    { id: EMP.frank, name: 'Frank Brown',   base: 2800 },
  ];

  const records = [];
  const now = new Date();
  // last 3 months
  for (let m = 2; m >= 0; m--) {
    const d = new Date(now.getFullYear(), now.getMonth() - m, 1);
    const year = d.getFullYear();
    const month = d.getMonth() + 1;

    for (const emp of empList) {
      records.push({
        id: `${emp.id}_${year}_${String(month).padStart(2,'0')}`,
        employeeId: emp.id,
        employeeName: emp.name,
        month,
        year,
        salaryStructure: {
          id: `ss-${emp.id}`,
          employeeId: emp.id,
          baseSalary: emp.base,
          transportAllowance: 200,
          housingAllowance: 400,
          mealAllowance: 100,
          overtimePay: 0,
          bonus: month === 12 ? emp.base * 0.1 : 0,
          taxDeduction: emp.base * 0.1,
          nssf: 50,
          unpaidLeaveDeduction: 0,
          effectiveDate: ts(new Date(year, month - 1, 1)),
          currency: 'USD',
        },
        generatedAt: ts(new Date(year, month - 1, 1)),
        status: m === 0 ? 'draft' : 'finalized',
      });
    }
  }

  const batch = db.batch();
  for (const r of records) {
    const { id, ...data } = r;
    batch.set(db.collection('payroll_records').doc(id), data, { merge: true });
  }
  await batch.commit();
}

async function seedExpenses() {
  console.log('  → expense_claims');
  const claims = [
    {
      id: 'exp-001',
      employeeId: EMP.alice, employeeName: 'Alice Johnson',
      title: 'Client dinner', amount: 120.5, currency: 'USD',
      category: 'meal', date: ts(daysAgo(10)),
      submittedAt: ts(daysAgo(9)),
      receiptUrl: null, status: 'approved',
      reviewedBy: ADMIN_UID, reviewedAt: ts(daysAgo(8)),
      notes: 'Approved for team dinner',
    },
    {
      id: 'exp-002',
      employeeId: EMP.bob, employeeName: 'Bob Smith',
      title: 'Conference travel', amount: 350, currency: 'USD',
      category: 'travel', date: ts(daysAgo(5)),
      submittedAt: ts(daysAgo(4)),
      receiptUrl: null, status: 'pending',
      reviewedBy: null, reviewedAt: null, notes: null,
    },
    {
      id: 'exp-003',
      employeeId: EMP.eve, employeeName: 'Eve Martinez',
      title: 'Marketing materials', amount: 85, currency: 'USD',
      category: 'other', date: ts(daysAgo(3)),
      submittedAt: ts(daysAgo(2)),
      receiptUrl: null, status: 'pending',
      reviewedBy: null, reviewedAt: null, notes: null,
    },
    {
      id: 'exp-004',
      employeeId: EMP.carol, employeeName: 'Carol White',
      title: 'Hotel accommodation', amount: 220, currency: 'USD',
      category: 'accommodation', date: ts(daysAgo(15)),
      submittedAt: ts(daysAgo(14)),
      receiptUrl: null, status: 'rejected',
      reviewedBy: ADMIN_UID, reviewedAt: ts(daysAgo(13)),
      notes: 'Missing receipt',
    },
  ];

  const batch = db.batch();
  for (const c of claims) {
    const { id, ...data } = c;
    batch.set(db.collection('expense_claims').doc(id), data, { merge: true });
  }
  await batch.commit();
}

async function seedPerformance() {
  console.log('  → performance_reviews');
  const reviews = [
    {
      id: 'pr-alice-q3-2026',
      employeeId: EMP.alice, employeeName: 'Alice Johnson',
      reviewerId: ADMIN_UID,
      period: 'q3', year: 2026,
      kpis: [
        { title: 'Team Velocity', target: 100, actual: 92, weight: 0.4 },
        { title: 'Code Quality Score', target: 90, actual: 88, weight: 0.3 },
        { title: 'Delivery On Time', target: 95, actual: 95, weight: 0.3 },
      ],
      overallRating: 4.2,
      comments: 'Strong quarter. Delivery was consistently on time.',
      status: 'submitted',
      createdAt: ts(daysAgo(30)),
      submittedAt: ts(daysAgo(25)),
    },
    {
      id: 'pr-bob-q3-2026',
      employeeId: EMP.bob, employeeName: 'Bob Smith',
      reviewerId: EMP.alice,
      period: 'q3', year: 2026,
      kpis: [
        { title: 'PRs Merged', target: 30, actual: 28, weight: 0.5 },
        { title: 'Bug Fix Rate', target: 90, actual: 85, weight: 0.5 },
      ],
      overallRating: 3.8,
      comments: 'Good technical skills. Work on communication.',
      status: 'submitted',
      createdAt: ts(daysAgo(28)),
      submittedAt: ts(daysAgo(20)),
    },
    {
      id: 'pr-frank-probation-2026',
      employeeId: EMP.frank, employeeName: 'Frank Brown',
      reviewerId: EMP.alice,
      period: 'probation', year: 2026,
      kpis: [
        { title: 'Onboarding Tasks Completed', target: 10, actual: 7, weight: 0.6 },
        { title: 'First PR Quality', target: 80, actual: 75, weight: 0.4 },
      ],
      overallRating: 3.2,
      comments: 'Good start. Continue improving code review skills.',
      status: 'draft',
      createdAt: ts(daysAgo(5)),
      submittedAt: null,
    },
  ];

  const batch = db.batch();
  for (const r of reviews) {
    const { id, ...data } = r;
    batch.set(db.collection('performance_reviews').doc(id), data, { merge: true });
  }
  await batch.commit();
}

async function seedOnboarding() {
  console.log('  → onboarding_tasks');
  const now = new Date();

  const tasks = [
    // Frank (new hire — probation)
    { id: 'ob-frank-01', employeeId: EMP.frank, title: 'Sign employment contract', description: 'Review and sign the employment agreement.', category: 'documents', isCompleted: true, dueDate: ts(daysAgo(25)), completedAt: ts(daysAgo(28)), assignedTo: ADMIN_UID },
    { id: 'ob-frank-02', employeeId: EMP.frank, title: 'Submit ID documents', description: 'Provide passport / national ID copy to HR.', category: 'documents', isCompleted: true, dueDate: ts(daysAgo(25)), completedAt: ts(daysAgo(27)), assignedTo: ADMIN_UID },
    { id: 'ob-frank-03', employeeId: EMP.frank, title: 'Set up company email', description: 'Activate your corporate email account.', category: 'it', isCompleted: true, dueDate: ts(daysAgo(29)), completedAt: ts(daysAgo(29)), assignedTo: ADMIN_UID },
    { id: 'ob-frank-04', employeeId: EMP.frank, title: 'Configure laptop & VPN', description: 'Install required software and connect to VPN.', category: 'it', isCompleted: true, dueDate: ts(daysAgo(28)), completedAt: ts(daysAgo(28)), assignedTo: ADMIN_UID },
    { id: 'ob-frank-05', employeeId: EMP.frank, title: 'Office orientation tour', description: 'Guided walkthrough of facilities.', category: 'orientation', isCompleted: true, dueDate: ts(daysAgo(29)), completedAt: ts(daysAgo(29)), assignedTo: ADMIN_UID },
    { id: 'ob-frank-06', employeeId: EMP.frank, title: 'Meet the team', description: 'Introduction session with direct team members.', category: 'orientation', isCompleted: false, dueDate: ts(daysAgo(23)), completedAt: null, assignedTo: EMP.alice },
    { id: 'ob-frank-07', employeeId: EMP.frank, title: 'Complete product training', description: 'Finish the core product e-learning modules.', category: 'training', isCompleted: false, dueDate: ts(daysFromNow(5)), completedAt: null, assignedTo: EMP.alice },
    { id: 'ob-frank-08', employeeId: EMP.frank, title: 'Shadow a colleague', description: 'Spend a day observing a senior team member.', category: 'training', isCompleted: false, dueDate: ts(daysFromNow(7)), completedAt: null, assignedTo: EMP.alice },
    { id: 'ob-frank-09', employeeId: EMP.frank, title: 'Read code-of-conduct policy', description: 'Read and acknowledge the company code-of-conduct.', category: 'compliance', isCompleted: true, dueDate: ts(daysAgo(25)), completedAt: ts(daysAgo(26)), assignedTo: ADMIN_UID },
    { id: 'ob-frank-10', employeeId: EMP.frank, title: 'Complete data-privacy training', description: 'Finish the mandatory GDPR / data-privacy module.', category: 'compliance', isCompleted: false, dueDate: ts(daysFromNow(14)), completedAt: null, assignedTo: ADMIN_UID },
  ];

  const batch = db.batch();
  for (const t of tasks) {
    const { id, ...data } = t;
    batch.set(db.collection('onboarding_tasks').doc(id), data, { merge: true });
  }
  await batch.commit();
}

async function seedShifts() {
  console.log('  → shifts + shift_assignments');

  // Shift definitions
  const shifts = [
    { id: SHIFT.morning,   name: 'Morning A',   type: 'morning',   startTime: '06:00', endTime: '14:00', departmentId: null },
    { id: SHIFT.afternoon, name: 'Afternoon B',  type: 'afternoon', startTime: '14:00', endTime: '22:00', departmentId: null },
    { id: SHIFT.night,     name: 'Night C',      type: 'night',     startTime: '22:00', endTime: '06:00', departmentId: null },
  ];

  const batchS = db.batch();
  for (const s of shifts) {
    const { id, ...data } = s;
    batchS.set(db.collection('shifts').doc(id), data, { merge: true });
  }
  await batchS.commit();

  // Weekly shift assignments (this week Mon–Fri)
  const empAssign = [
    { empId: EMP.alice,  empName: 'Alice Johnson', shiftId: SHIFT.morning,   shiftName: 'Morning A' },
    { empId: EMP.bob,    empName: 'Bob Smith',     shiftId: SHIFT.morning,   shiftName: 'Morning A' },
    { empId: EMP.carol,  empName: 'Carol White',   shiftId: SHIFT.afternoon, shiftName: 'Afternoon B' },
    { empId: EMP.david,  empName: 'David Lee',     shiftId: SHIFT.afternoon, shiftName: 'Afternoon B' },
    { empId: EMP.eve,    empName: 'Eve Martinez',  shiftId: SHIFT.morning,   shiftName: 'Morning A' },
    { empId: EMP.frank,  empName: 'Frank Brown',   shiftId: SHIFT.morning,   shiftName: 'Morning A' },
  ];

  // Find this week's Monday
  const today = new Date();
  const dow = today.getDay(); // 0=Sun
  const monday = new Date(today);
  monday.setDate(today.getDate() - (dow === 0 ? 6 : dow - 1));
  monday.setHours(0, 0, 0, 0);

  const batchA = db.batch();
  for (let d = 0; d < 5; d++) {
    const day = new Date(monday);
    day.setDate(monday.getDate() + d);
    const dateStr = day.toISOString().split('T')[0];

    for (const e of empAssign) {
      const docId = `${e.empId}_${dateStr}`;
      batchA.set(db.collection('shift_assignments').doc(docId), {
        employeeId: e.empId,
        employeeName: e.empName,
        shiftId: e.shiftId,
        shiftName: e.shiftName,
        date: Timestamp.fromDate(day),
        note: null,
      }, { merge: true });
    }
  }
  await batchA.commit();
}

async function seedNotifications() {
  console.log('  → notifications');
  const notifications = [
    {
      id: 'notif-001',
      userId: EMP.bob, title: 'Leave Request Pending',
      body: 'Your annual leave request (Dec 25–27) is under review.',
      type: 'leaveApproved', isRead: false,
      createdAt: ts(daysAgo(1)), data: { leaveRequestId: 'lr-001' },
    },
    {
      id: 'notif-002',
      userId: EMP.carol, title: 'Leave Approved',
      body: 'Your sick leave request has been approved.',
      type: 'leaveApproved', isRead: true,
      createdAt: ts(daysAgo(5)), data: { leaveRequestId: 'lr-002' },
    },
    {
      id: 'notif-003',
      userId: EMP.frank, title: 'Leave Rejected',
      body: 'Your sick leave request was rejected. Please contact HR.',
      type: 'leaveRejected', isRead: false,
      createdAt: ts(daysAgo(2)), data: { leaveRequestId: 'lr-004' },
    },
    {
      id: 'notif-004',
      userId: EMP.alice, title: 'Shift Assigned',
      body: 'You have been assigned Morning A shift this week.',
      type: 'shiftAssigned', isRead: true,
      createdAt: ts(daysAgo(3)), data: {},
    },
    {
      id: 'notif-005',
      userId: EMP.bob, title: 'Expense Claim Update',
      body: 'Your conference travel expense claim is pending approval.',
      type: 'expenseApproved', isRead: false,
      createdAt: ts(daysAgo(4)), data: { expenseClaimId: 'exp-002' },
    },
  ];

  const batch = db.batch();
  for (const n of notifications) {
    const { id, ...data } = n;
    batch.set(db.collection('notifications').doc(id), data, { merge: true });
  }
  await batch.commit();
}

async function seedAuditLogs() {
  console.log('  → audit_logs');
  const logs = [
    {
      id: 'audit-001',
      actorId: ADMIN_UID, actorName: 'HR Admin',
      targetId: EMP.alice, targetName: 'Alice Johnson',
      action: 'roleChanged',
      details: { from: 'employee', to: 'manager' },
      timestamp: ts(daysAgo(100)),
    },
    {
      id: 'audit-002',
      actorId: ADMIN_UID, actorName: 'HR Admin',
      targetId: EMP.bob, targetName: 'Bob Smith',
      action: 'salaryUpdated',
      details: { from: 3500, to: 4000, currency: 'USD' },
      timestamp: ts(daysAgo(60)),
    },
    {
      id: 'audit-003',
      actorId: ADMIN_UID, actorName: 'HR Admin',
      targetId: 'lr-002', targetName: 'Carol White',
      action: 'leaveApproved',
      details: { type: 'sick', days: 3 },
      timestamp: ts(daysAgo(5)),
    },
    {
      id: 'audit-004',
      actorId: ADMIN_UID, actorName: 'HR Admin',
      targetId: EMP.frank, targetName: 'Frank Brown',
      action: 'employeeCreated',
      details: { jobTitle: 'Junior Developer', department: 'Engineering' },
      timestamp: ts(daysAgo(30)),
    },
    {
      id: 'audit-005',
      actorId: ADMIN_UID, actorName: 'HR Admin',
      targetId: 'exp-001', targetName: 'Alice Johnson',
      action: 'expenseApproved',
      details: { amount: 120.5, currency: 'USD', title: 'Client dinner' },
      timestamp: ts(daysAgo(8)),
    },
  ];

  const batch = db.batch();
  for (const l of logs) {
    const { id, ...data } = l;
    batch.set(db.collection('audit_logs').doc(id), data, { merge: true });
  }
  await batch.commit();
}

// ─── Main ────────────────────────────────────────────────────────────────────

async function main() {
  console.log('🌱 Starting HR Firestore seed...\n');
  try {
    await seedUsers();
    await seedDepartments();
    await seedEmployees();
    await seedLeave();
    await seedAttendance();
    await seedPayroll();
    await seedExpenses();
    await seedPerformance();
    await seedOnboarding();
    await seedShifts();
    await seedNotifications();
    await seedAuditLogs();

    console.log('\n✅ All 14 collections seeded successfully!');
    console.log('\nCollections created:');
    const cols = [
      'users', 'departments', 'employees', 'leave_requests',
      'leave_balances', 'attendance_logs', 'payroll_records',
      'expense_claims', 'performance_reviews', 'onboarding_tasks',
      'shifts', 'shift_assignments', 'notifications', 'audit_logs',
    ];
    cols.forEach((c, i) => console.log(`  ${i + 1}. ${c}`));
  } catch (err) {
    console.error('\n❌ Seed failed:', err.message);
    process.exit(1);
  }
}

main();
