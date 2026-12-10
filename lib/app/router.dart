import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/attendance/presentation/attendance_screen.dart';
import '../../features/audit/presentation/audit_screen.dart';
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
  final refresh = ValueNotifier<int>(0);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/attendance',
    refreshListenable: refresh,
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      final isOnLogin = state.matchedLocation == '/login';
      if (session.isLoading) return null;
      final signedIn = session.value != null;
      if (!signedIn) return isOnLogin ? null : '/login';
      if (isOnLogin) return '/attendance';
      return null;
    },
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
          GoRoute(path: '/profile/change-password', builder: (context, state) => const ChangePasswordScreen()),
          GoRoute(
            path: '/employees/:id',
            builder: (context, state) =>
                EmployeeDetailScreen(employeeId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: '/employees/:id/edit',
            builder: (context, state) {
              // The Employee object is passed via GoRouter extra when
              // navigating from the detail screen.
              final emp = state.extra;
              if (emp is Employee) return EmployeeEditScreen(employee: emp);
              return EmployeeDetailScreen(
                  employeeId: state.pathParameters['id']!);
            },
          ),
        ],
      ),
    ],
  );
});
