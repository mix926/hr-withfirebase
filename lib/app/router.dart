import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/attendance/presentation/attendance_screen.dart';
import '../../features/audit/presentation/audit_screen.dart';
import '../../features/auth/domain/user_permissions.dart';
import '../../features/auth/presentation/auth_providers.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/departments/presentation/departments_screen.dart';
import '../../features/employees/domain/employee.dart';
import '../../features/employees/presentation/employee_detail_screen.dart';
import '../../features/employees/presentation/employee_edit_screen.dart';
import '../../features/employees/presentation/employees_screen.dart';
import '../../features/expenses/presentation/expenses_screen.dart';
import '../../features/leave/presentation/leave_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/payroll/presentation/payslip_list_screen.dart';
import '../../features/performance/presentation/performance_screen.dart';
import '../../features/profile/presentation/change_password_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/shifts/presentation/shifts_screen.dart';
import '../../shared/widgets/app_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  // ValueNotifier<int> doubles as a ChangeNotifier that GoRouter subscribes
  // to.  Incrementing it triggers a re-evaluation of the redirect guard.
  final refresh = ValueNotifier<int>(0);

  // Track disposal so the listener never increments a disposed notifier.
  var disposed = false;

  ref.listen<AsyncValue<dynamic>>(sessionProvider, (_, next) {
    if (!disposed) refresh.value++;
  });

  ref.onDispose(() {
    disposed = true;
    refresh.dispose();
  });

  return GoRouter(
    initialLocation: '/attendance',
    refreshListenable: refresh,

    // ── Global redirect guard ─────────────────────────────────────────────
    redirect: (context, state) {
      // Wrap the entire body so a thrown exception (stale ref, concurrent
      // dispose) never propagates into GoRouter and freezes the navigator.
      try {
        final session  = ref.read(sessionProvider);
        final location = state.matchedLocation;
        final isLogin  = location == '/login';

        // Still loading — do nothing; the refresh listener fires again when
        // the session resolves.
        if (session.isLoading) return null;

        // Session error — send to /login for a clean retry.  The stream will
        // emit a new value the next time Firebase Auth state changes.
        if (session.hasError) return isLogin ? null : '/login';

        final user = session.value;

        // Not authenticated.
        if (user == null) return isLogin ? null : '/login';

        // Already authenticated but on /login.
        if (isLogin) return '/attendance';

        // HR-admin only: /dashboard, /audit.
        if ((location.startsWith('/dashboard') ||
                location.startsWith('/audit')) &&
            !user.canViewDashboard) {
          return '/attendance';
        }

        // HR-admin + manager only: /employees, /departments, /shifts.
        if ((location.startsWith('/employees') ||
                location.startsWith('/departments') ||
                location.startsWith('/shifts')) &&
            !user.canViewFullDirectory) {
          return '/attendance';
        }

        return null;
      } catch (_) {
        // Redirect threw unexpectedly — stay put rather than crashing.
        return null;
      }
    },

    // ── Route table ───────────────────────────────────────────────────────
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(path: '/attendance',    builder: (context, state) => const AttendanceScreen()),
          GoRoute(path: '/leave',         builder: (context, state) => const LeaveScreen()),
          GoRoute(path: '/payroll',       builder: (context, state) => const PayslipListScreen()),
          GoRoute(path: '/expenses',      builder: (context, state) => const ExpensesScreen()),
          GoRoute(path: '/performance',   builder: (context, state) => const PerformanceScreen()),
          GoRoute(path: '/onboarding',    builder: (context, state) => const OnboardingScreen()),
          GoRoute(path: '/employees',     builder: (context, state) => const EmployeesScreen()),
          GoRoute(path: '/departments',   builder: (context, state) => const DepartmentsScreen()),
          GoRoute(path: '/shifts',        builder: (context, state) => const ShiftsScreen()),
          GoRoute(path: '/dashboard',     builder: (context, state) => const DashboardScreen()),
          GoRoute(path: '/audit',         builder: (context, state) => const AuditScreen()),
          GoRoute(path: '/notifications', builder: (context, state) => const NotificationsScreen()),
          GoRoute(path: '/profile',       builder: (context, state) => const ProfileScreen()),
          GoRoute(
            path: '/profile/change-password',
            builder: (context, state) => const ChangePasswordScreen(),
          ),
          GoRoute(
            path: '/employees/:id',
            builder: (context, state) =>
                EmployeeDetailScreen(employeeId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/employees/:id/edit',
            builder: (context, state) {
              final emp = state.extra;
              if (emp is Employee) return EmployeeEditScreen(employee: emp);
              return EmployeeDetailScreen(
                  employeeId: state.pathParameters['id']!);
            },
          ),
        ],
      ),
    ],

    // ── Error page ────────────────────────────────────────────────────────
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.link_off_rounded, size: 48, color: Colors.grey),
            const SizedBox(height: 16),
            Text('Page not found: ${state.matchedLocation}'),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => context.go('/attendance'),
              child: const Text('Go home'),
            ),
          ],
        ),
      ),
    ),
  );
});
