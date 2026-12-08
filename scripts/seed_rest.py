#!/usr/bin/env python3
"""
HR System seeder that needs NO service-account key.

Authorization:
  - Firestore writes: the local Firebase CLI OAuth token
    (~/.config/configstore/firebase-tools.json) which has cloud-platform
    scope — the same privileged path the Admin SDK uses.
  - Auth user creation: the project's web API key (client signUp API).

Idempotent: every write uses a deterministic document ID / merge, and
existing users are looked up instead of duplicated.
"""

import json
import os
import sys
import time
import urllib.request
import urllib.error

PROJECT = 'hr-withfirebase-app'
DB = f'projects/{PROJECT}/databases/(default)/documents'
WEB_API_KEY = 'AIzaSyAHVqc-YukOLzmEewl5ds3aj5rW4XHgjcw'
ADMIN_EMAIL = 'moengmix12345@gmail.com'
DEMO_PASS = os.environ.get('DEMO_PASS', 'Demo#2026')

TOKEN = json.load(open(os.path.expanduser(
    '~/.config/configstore/firebase-tools.json')))['tokens']['access_token']

LEAVE_ENTITLEMENTS = {'annual': 20, 'sick': 10, 'maternity': 90,
                      'paternity': 5, 'unpaid': 0}

DEPARTMENTS = [
    ('eng', 'Engineering', 'Product engineering and QA'),
    ('hr', 'People & Culture', 'HR operations'),
    ('sales', 'Sales', 'Revenue and accounts'),
    ('finance', 'Finance', 'Accounting and payroll'),
    ('ops', 'Operations', 'Facilities and support'),
    ('it', 'IT', 'Internal IT and security'),
]

DEMO_EMPLOYEES = [
    dict(email='amara.osei@demo-hr.local', firstName='Amara', lastName='Osei',
         jobTitle='Senior Engineer', departmentId='eng', employmentType='fullTime',
         status='active', manager=True, baseSalary=4200),
    dict(email='budi.santoso@demo-hr.local', firstName='Budi', lastName='Santoso',
         jobTitle='Sales Manager', departmentId='sales', employmentType='fullTime',
         status='active', manager=True, baseSalary=3800),
    dict(email='chloe.martin@demo-hr.local', firstName='Chloe', lastName='Martin',
         jobTitle='HR Specialist', departmentId='hr', employmentType='fullTime',
         status='active', manager=False, baseSalary=3100),
    dict(email='dara.nur@demo-hr.local', firstName='Dara', lastName='Nur',
         jobTitle='Accountant', departmentId='finance', employmentType='fullTime',
         status='active', manager=False, baseSalary=3400),
    dict(email='emil.weber@demo-hr.local', firstName='Emil', lastName='Weber',
         jobTitle='Support Agent', departmentId='ops', employmentType='partTime',
         status='active', manager=False, baseSalary=1600),
    dict(email='farah.ali@demo-hr.local', firstName='Farah', lastName='Ali',
         jobTitle='IT Analyst', departmentId='it', employmentType='contract',
         status='onboarding', manager=False, baseSalary=2800),
]

SHIFTS = [
    ('shift_morning', 'Morning A', 'morning', '06:00', '14:00'),
    ('shift_afternoon', 'Afternoon B', 'afternoon', '14:00', '22:00'),
    ('shift_night', 'Night C', 'night', '22:00', '06:00'),
    ('shift_flex', 'Flex Core', 'flexible', '09:00', '18:00'),
]


# ── helpers ───────────────────────────────────────────────────────────────────

def firestore_write(path, fields, merge=True):
    """PATCH (merge) a document; creates it when absent."""
    masks = [f'updateMask.fieldPaths={k}' for k in fields]
    url = f'https://firestore.googleapis.com/v1/{DB}/{path}?' + '&'.join(masks)
    body = json.dumps({'fields': fields}).encode()
    req = urllib.request.Request(url, method='PATCH', data=body, headers={
        'Authorization': f'Bearer {TOKEN}',
        'Content-Type': 'application/json'})
    try:
        r = urllib.request.urlopen(req)
        return r.status == 200
    except urllib.error.HTTPError as e:
        print('  firestore write failed:', path, e.code, e.read().decode()[:300])
        return False


def firestore_add(collection, doc_id, fields):
    return firestore_write(f'{collection}/{doc_id}', fields)


def s(v):  return {'stringValue': str(v)}
def n(v):  return {'integerValue': str(int(v))}
def d(v):  return {'doubleValue': str(float(v))}
def ts(v): return {'timestampValue': v}


def get_or_create_auth_user(email, password, display_name):
    """Returns the uid, creating the Auth user via the client API if needed."""
    def post(action, payload):
        req = urllib.request.Request(
            f'https://identitytoolkit.googleapis.com/v1/accounts:{action}'
            f'?key={WEB_API_KEY}',
            data=json.dumps(payload).encode(),
            headers={'Content-Type': 'application/json'})
        try:
            return json.loads(urllib.request.urlopen(req).read())
        except urllib.error.HTTPError as e:
            return {'error': json.loads(e.read())}

    r = post('signInWithPassword', {'email': email, 'password': password,
                                    'returnSecureToken': True})
    if 'localId' in r:
        return r['localId'], False
    if r.get('error', {}).get('message') not in ('EMAIL_NOT_FOUND',
                                                 'INVALID_PASSWORD',
                                                 'INVALID_LOGIN_CREDENTIALS'):
        print(f'  unexpected sign-in error for {email}:',
              r.get('error', {}).get('message'))
    r = post('signUp', {'email': email, 'password': password,
                        'returnSecureToken': True})
    if 'localId' in r:
        # Optionally set displayName in a second call.
        return r['localId'], True
    raise SystemExit(f'could not create auth user {email}: {r}')


def main():
    now = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())
    today = time.strftime('%Y-%m-%d', time.gmtime())

    print(f'Seeding workspace (admin: {ADMIN_EMAIL})')

    # Admin uid (exists — created/verified earlier).
    admin = get_or_create_auth_user(ADMIN_EMAIL, os.environ.get('ADMIN_PASS', ''), 'HR Admin')
    admin_uid = admin[0]
    print('admin uid:', admin_uid)

    # 1. Departments
    for did, name, desc in DEPARTMENTS:
        firestore_add('departments', did,
                      {'name': s(name), 'description': s(desc)})
    print(f'departments: {len(DEPARTMENTS)}')

    # 2. Demo users + employees
    manager_of = {}
    for emp in DEMO_EMPLOYEES:
        role = 'manager' if emp['manager'] else 'employee'
        uid, created = get_or_create_auth_user(
            emp['email'], DEMO_PASS, f"{emp['firstName']} {emp['lastName']}")
        print(f"  {emp['email']} ({role}) {'created' if created else 'exists'} → {uid}")

        firestore_add('users', uid, {
            'role': s(role), 'email': s(emp['email']),
            'displayName': s(f"{emp['firstName']} {emp['lastName']}"),
            'departmentId': s(emp['departmentId']), 'createdAt': ts(now)})
        firestore_add('employees', uid, {
            'firstName': s(emp['firstName']), 'lastName': s(emp['lastName']),
            'email': s(emp['email']), 'jobTitle': s(emp['jobTitle']),
            'departmentId': s(emp['departmentId']),
            'employmentType': s(emp['employmentType']),
            'status': s(emp['status']),
            'hireDate': ts('2026-01-15T00:00:00Z'),
            'searchKey': s(f"{emp['lastName'].lower()} {emp['firstName'].lower()}")})
        firestore_add('salary_structures', uid, {
            'employeeId': s(uid), 'baseSalary': d(emp['baseSalary']),
            'transportAllowance': d(150), 'housingAllowance': d(300),
            'mealAllowance': d(100), 'overtimePay': d(0), 'bonus': d(0),
            'taxDeduction': d(round(emp['baseSalary'] * 0.1)),
            'nssf': d(round(emp['baseSalary'] * 0.05)),
            'unpaidLeaveDeduction': d(0),
            'effectiveDate': ts('2026-01-15T00:00:00Z'),
            'currency': s('USD'), 'active': {'booleanValue': True}})
        for ltype, total in LEAVE_ENTITLEMENTS.items():
            firestore_add('leave_balances', f'{uid}_{ltype}', {
                'employeeId': s(uid), 'type': s(ltype),
                'totalDays': n(total), 'usedDays': n(0)})
        if emp['manager']:
            manager_of[emp['departmentId']] = uid

    for emp in DEMO_EMPLOYEES:
        pass  # manager links need uids; collected below

    # 3. Manager links
    for emp in DEMO_EMPLOYEES:
        mgr = manager_of.get(emp['departmentId'])
        if mgr:
            # find this employee's uid again (cheap: signIn)
            uid, _ = get_or_create_auth_user(
                emp['email'], DEMO_PASS, f"{emp['firstName']} {emp['lastName']}")
            if uid != mgr:
                firestore_write(f'employees/{uid}', {'managerId': s(mgr)})

    # 4. Shifts
    for sid, name, stype, start, end in SHIFTS:
        firestore_add('shifts', sid, {
            'name': s(name), 'type': s(stype),
            'startTime': s(start), 'endTime': s(end),
            'departmentId': {'nullValue': None}})
    print(f'shifts: {len(SHIFTS)}')

    # 5. Sample workflow data
    farah_uid, _ = get_or_create_auth_user(
        'farah.ali@demo-hr.local', DEMO_PASS, 'Farah Ali')

    firestore_add('leave_requests', f'seed_pending_{today}', {
        'employeeId': s(farah_uid), 'employeeName': s('Farah Ali'),
        'type': s('annual'),
        'startDate': ts('2026-12-20T00:00:00Z'),
        'endDate': ts('2026-12-22T00:00:00Z'),
        'status': s('pending'), 'requestedAt': ts(now),
        'reason': s('Family visit'),
        'reviewedBy': {'nullValue': None},
        'reviewedAt': {'nullValue': None}})

    onboarding = [
        ('Sign employment contract', 'documents', True),
        ('Upload ID and tax forms', 'documents', True),
        ('Issue laptop and accounts', 'it', False),
        ('Security policy walkthrough', 'compliance', False),
        ('Team introduction meeting', 'orientation', False),
        ('First-week training plan', 'training', False),
    ]
    for i, (title, cat, done) in enumerate(onboarding):
        firestore_add('onboarding_tasks', f'seed_farah_{i}', {
            'employeeId': s(farah_uid), 'title': s(title), 'category': s(cat),
            'isCompleted': {'booleanValue': done},
            'dueDate': ts('2026-12-28T00:00:00Z'),
            'completedAt': ts(now) if done else {'nullValue': None},
            'assignedTo': s(admin_uid)})

    # Admin notification + audit entry (auto id: use deterministic ids)
    firestore_add('notifications', f'seed_admin_{today}', {
        'userId': s(admin_uid), 'title': s('Workspace ready'),
        'body': s('Your HR workspace is seeded: 6 departments, 6 demo users, '
                  'shifts, a pending leave request, and onboarding tasks.'),
        'type': s('general'), 'isRead': {'booleanValue': False},
        'createdAt': ts(now), 'data': {'nullValue': None}})
    firestore_add('audit_logs', f'seed_audit_{today}', {
        'actorId': s(admin_uid), 'action': s('seed'),
        'targetType': s('workspace'), 'targetId': s('initial'),
        'timestamp': ts(now),
        'details': {'mapValue': {'fields': {
            'departments': n(len(DEPARTMENTS)),
            'demoEmployees': n(len(DEMO_EMPLOYEES))}}}})

    print('\nDone. Demo password for seed users:', 'DEMO_PASS env value')
    print(f'admin: {ADMIN_EMAIL} / your password')


if __name__ == '__main__':
    main()
