import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/domain/user_permissions.dart';
import '../../features/auth/presentation/auth_providers.dart';
import '../../features/notifications/presentation/notification_providers.dart';

typedef _Dest = ({String path, IconData icon, String label, bool allRoles});

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  static const _destinations = <_Dest>[
    (path: '/attendance',   icon: Icons.fact_check_outlined,   label: 'Attendance',   allRoles: true),
    (path: '/leave',        icon: Icons.beach_access_outlined,  label: 'Leave',        allRoles: true),
    (path: '/payroll',      icon: Icons.payments_outlined,      label: 'Payroll',      allRoles: true),
    (path: '/expenses',     icon: Icons.receipt_long_outlined,  label: 'Expenses',     allRoles: true),
    (path: '/performance',  icon: Icons.bar_chart_outlined,     label: 'Performance',  allRoles: true),
    (path: '/onboarding',   icon: Icons.checklist_outlined,     label: 'Onboarding',   allRoles: true),
    (path: '/employees',    icon: Icons.people_outline,         label: 'Directory',    allRoles: false),
    (path: '/departments',  icon: Icons.business_outlined,      label: 'Departments',  allRoles: false),
    (path: '/shifts',       icon: Icons.calendar_month_outlined,label: 'Shifts',       allRoles: false),
    (path: '/dashboard',    icon: Icons.dashboard_outlined,     label: 'Dashboard',    allRoles: false),
    (path: '/audit',        icon: Icons.history_edu_outlined,   label: 'Audit',        allRoles: false),
    (path: '/notifications',icon: Icons.notifications_outlined, label: 'Alerts',       allRoles: true),
  ];

  String _title(String location) => switch (location) {
        '/employees'   => 'Employee Directory',
        '/departments' => 'Departments',
        '/leave'       => 'Leave Requests',
        '/shifts'      => 'Shift Schedule',
        '/payroll'     => 'Payslips',
        '/expenses'    => 'Expense Claims',
        '/performance' => 'Performance Reviews',
        '/onboarding'  => 'Onboarding',
        '/dashboard'   => 'HR Dashboard',
        '/audit'       => 'Audit Logs',
        '/notifications'=> 'Notifications',
        _              => 'Attendance',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final canViewPrivileged = user?.canViewFullDirectory ?? false;
    final unread = ref.watch(unreadNotificationsProvider).value?.length ?? 0;

    final location = GoRouterState.of(context).matchedLocation;

    final dests = _destinations
        .where((d) => d.allRoles || canViewPrivileged)
        .toList();

    Widget iconFor(_Dest d) {
      if (d.path == '/notifications' && unread > 0) {
        return Badge(label: Text('$unread'), child: Icon(d.icon));
      }
      return Icon(d.icon);
    }

    final appBar = AppBar(
      title: Text(_title(location)),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Chip(
            label: Text(user?.role.label ?? ''),
            visualDensity: VisualDensity.compact,
          ),
        ),
        IconButton(
          tooltip: 'Sign out',
          icon: const Icon(Icons.logout),
          onPressed: () =>
              ref.read(loginControllerProvider.notifier).signOut(),
        ),
      ],
    );

    final selectedIndex = () {
      final i = dests.indexWhere((d) => location.startsWith(d.path));
      return i < 0 ? 0 : i;
    }();

    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 720;

      if (wide) {
        return Scaffold(
          appBar: appBar,
          body: Row(
            children: [
              NavigationRail(
                selectedIndex: selectedIndex,
                onDestinationSelected: (i) => context.go(dests[i].path),
                labelType: NavigationRailLabelType.all,
                destinations: [
                  for (final d in dests)
                    NavigationRailDestination(
                      icon: iconFor(d),
                      label: Text(d.label),
                    ),
                ],
              ),
              const VerticalDivider(width: 0),
              Expanded(child: child),
            ],
          ),
        );
      }

      // Mobile: show up to 5 items in bottom nav; overflow goes in drawer.
      final bottomDests = dests.take(5).toList();
      final drawerDests = dests.skip(5).toList();

      return Scaffold(
        appBar: appBar,
        drawer: drawerDests.isEmpty
            ? null
            : Drawer(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    DrawerHeader(
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      child: Text(
                        user?.displayName ?? user?.email ?? 'HR System',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    for (final d in drawerDests)
                      ListTile(
                        leading: iconFor(d),
                        title: Text(d.label),
                        selected: location.startsWith(d.path),
                        onTap: () {
                          Navigator.pop(context);
                          context.go(d.path);
                        },
                      ),
                  ],
                ),
              ),
        body: child,
        bottomNavigationBar: NavigationBar(
          selectedIndex: selectedIndex < bottomDests.length
              ? selectedIndex
              : 0,
          onDestinationSelected: (i) => context.go(bottomDests[i].path),
          destinations: [
            for (final d in bottomDests)
              NavigationDestination(icon: iconFor(d), label: d.label),
          ],
        ),
      );
    });
  }
}
