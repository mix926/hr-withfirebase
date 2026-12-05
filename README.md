# HR System — Flutter + Firebase (Production)

A production-grade Human Resources management app built with **feature-first architecture**, **Riverpod 3** state management, and **Firebase** (Auth, Firestore, Storage).

## Features

| Module | Description |
|---|---|
| **Auth & RBAC** | Email/password sign-in, role resolution via Firebase Custom Claims → `users/{uid}` fallback, GoRouter redirect guards, role-gated UI |
| **Employee Directory** | Paginated, indexed search + filter (department, type, status), cursor pagination via `startAfterDocument` |
| **Employee Profile** | Detail view with photo (CachedNetworkImage), HR-admin edit form with Firebase Storage avatar upload |
| **Departments** | CRUD management screen (HR admin), used as reference in employee and shift filters |
| **Leave & Approvals** | Submit with balance validation, Firestore transaction for atomic approve + balance deduction, manager queue |
| **Attendance** | Clock in/out with `serverTimestamp`, deterministic per-day doc IDs, in-flight button guard, team log |
| **Payroll** | Salary structure (base, allowances, deductions), payslip generation, monthly list, PDF download |
| **Expense Claims** | Submit with photo receipt (Firebase Storage), finance approval workflow |
| **Performance Reviews** | KPI tracking, weighted scores, quarterly/annual cycles, manager review flow |
| **Onboarding Checklist** | Per-employee task list grouped by category, progress tracking, HR assignment |
| **Shift Management** | Shift definitions, weekly schedule grid, assignment by HR/manager |
| **HR Dashboard** | Headcount, on-leave, pending leave, present-today stats; fl_chart bar + pie charts |
| **Audit Logs** | Immutable log of sensitive changes (salary, role, leave approval) — HR admin only |
| **Notifications** | In-app notification list with unread badge, mark read/all-read |

## Architecture

```
lib/
├── app/           # GoRouter + MaterialApp.router
├── core/          # Firebase providers, typed Failure + mapFirebaseError, logger
├── shared/        # Adaptive shell (rail/drawer/bottom nav), shimmer, error/empty views
└── features/
    ├── auth/          domain │ data │ presentation
    ├── employees/     domain │ data │ presentation  (+ detail + edit screens)
    ├── departments/   domain │ data │ presentation
    ├── leave/         domain │ data │ presentation
    ├── attendance/    domain │ data │ presentation
    ├── payroll/       domain │ data │ presentation
    ├── expenses/      domain │ data │ presentation
    ├── performance/   domain │ data │ presentation
    ├── onboarding/    domain │ data │ presentation
    ├── shifts/        domain │ data │ presentation
    ├── dashboard/     presentation (FutureProvider aggregation + fl_chart)
    ├── audit/         domain │ data │ presentation
    └── notifications/ domain │ data │ presentation
```

### Riverpod conventions
- `Provider` — repositories / Firebase singletons (DI)
- `NotifierProvider` — sync UI state (filters, in-flight clock flag, week navigator)
- `AsyncNotifierProvider` — mutations (login, leave submit/review, payroll, expenses, performance)
- `StreamProvider` — realtime data (session, leave queue, attendance, notifications)
- `ref.watch` in builds · `ref.read` in callbacks · `ref.listen` for snackbars

## Getting started

1. `flutter pub get`
2. Connect Firebase:
   ```bash
   flutterfire configure
   ```
   Or manually place `google-services.json` → `android/app/` and `GoogleService-Info.plist` → `ios/Runner/`.

3. Seed a user role (Admin SDK, once per user):
   ```js
   admin.auth().setCustomUserClaims(uid, { role: 'hr_admin' });
   ```
   Or create `users/{uid}` document with `{ role: "hr_admin" }`.

4. Deploy security rules:
   ```bash
   firebase deploy --only firestore:rules
   ```

5. `flutter run`

## Required Firestore composite indexes

Create via the Firebase console (it offers a one-click link on first query failure):

| Collection | Fields |
|---|---|
| `employees` | `departmentId` ASC, `searchKey` ASC |
| `employees` | `employmentType` ASC, `searchKey` ASC |
| `employees` | `status` ASC, `searchKey` ASC |
| `leave_requests` | `status` ASC, `requestedAt` DESC |
| `leave_requests` | `employeeId` ASC, `requestedAt` DESC |
| `attendance_logs` | `employeeId` ASC, `date` DESC |
| `attendance_logs` | `date` ASC, `clockIn` DESC |
| `payroll_records` | `employeeId` ASC, `year` DESC, `month` DESC |
| `expense_claims` | `employeeId` ASC, `submittedAt` DESC |
| `expense_claims` | `status` ASC, `submittedAt` DESC |
| `performance_reviews` | `employeeId` ASC, `year` DESC |
| `onboarding_tasks` | `employeeId` ASC, `category` ASC |
| `shift_assignments` | `date` ASC, `shiftId` ASC |
| `notifications` | `userId` ASC, `createdAt` DESC |
| `audit_logs` | `timestamp` DESC |

## Verification

```bash
flutter analyze   # No issues found
flutter test      # All tests passed
```
# hr-withfirebase
