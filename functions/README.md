# HR System — Cloud Functions

Server-side logic that must not run in the client:

| Function | Trigger | Purpose |
|---|---|---|
| `onUserCreated` | Auth `user().onCreate` | Provisions `users/{uid}` doc (role: employee) and default `leave_balances` docs |
| `setUserRole` | Callable | HR admin promotes a user (sets custom claim + `users` doc). Requires the caller to hold the `hr_admin` claim |
| `onLeaveRequestCreated` | Firestore `leave_requests` onCreate | Server-side balance guard: rejects requests exceeding remaining balance, notifies the employee |
| `onLeaveStatusChanged` | Firestore `leave_requests` onUpdate | Notifies the employee on approve/reject, writes an `audit_logs` entry |
| `onExpenseReviewed` | Firestore `expense_claims` onUpdate | Notifies the employee on approve/reject |
| `generatePayrollDraft` | Scheduled (1st of month, 00:30 UTC) | Creates `draft` `payroll_records` for every active employee with a `salary_structures/{employeeId}` doc, idempotent per (employee, year, month) |

## Collections used

- `users/{uid}` — `{ role, email, displayName, departmentId, createdAt }`
- `leave_balances/{employeeId}_{type}` — `{ employeeId, type, totalDays, usedDays }`
- `salary_structures/{employeeId}` — source of truth for the scheduled draft:
  `{ baseSalary, transportAllowance, housingAllowance, mealAllowance, overtimePay, bonus, taxDeduction, nssf, unpaidLeaveDeduction, effectiveDate, currency }`
- `payroll_records` — written by the scheduler with the same flat shape the Flutter app reads
- `notifications/{autoId}` — `{ userId, title, body, type, isRead, createdAt, data }`
- `audit_logs/{autoId}` — `{ actorId, action, targetType, targetId, timestamp, details }`

## Deploy

```bash
cd functions && npm install
firebase deploy --only functions
```

Requires the Blaze plan and the Cloud Scheduler API enabled.

## Local unit tests

```bash
cd functions && npm test
```

Pure domain helpers (payroll math, leave working days, balance guard) are tested without emulators.
