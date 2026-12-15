import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/domain/user.dart';
import '../../features/auth/presentation/auth_providers.dart';
import '../../features/notifications/presentation/notification_providers.dart';
import '../../features/profile/presentation/profile_providers.dart';

// ── Who can see a nav destination ────────────────────────────────────────────

enum _Access { all, hrAndManager, hrOnly }

typedef _Dest = ({
  String path,
  IconData icon,
  IconData iconFilled,
  String label,
  _Access access,
});

// ── Shell ─────────────────────────────────────────────────────────────────────

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  static const _destinations = <_Dest>[
    (
      path: '/attendance',
      icon: Icons.fact_check_outlined,
      iconFilled: Icons.fact_check,
      label: 'Attendance',
      access: _Access.all,
    ),
    (
      path: '/leave',
      icon: Icons.beach_access_outlined,
      iconFilled: Icons.beach_access,
      label: 'Leave',
      access: _Access.all,
    ),
    (
      path: '/payroll',
      icon: Icons.payments_outlined,
      iconFilled: Icons.payments,
      label: 'Payroll',
      access: _Access.all,
    ),
    (
      path: '/expenses',
      icon: Icons.receipt_long_outlined,
      iconFilled: Icons.receipt_long,
      label: 'Expenses',
      access: _Access.all,
    ),
    (
      path: '/performance',
      icon: Icons.bar_chart_outlined,
      iconFilled: Icons.bar_chart,
      label: 'Performance',
      access: _Access.all,
    ),
    (
      path: '/onboarding',
      icon: Icons.checklist_outlined,
      iconFilled: Icons.checklist,
      label: 'Onboarding',
      access: _Access.all,
    ),
    (
      path: '/employees',
      icon: Icons.people_outline,
      iconFilled: Icons.people,
      label: 'Directory',
      access: _Access.hrAndManager,
    ),
    (
      path: '/departments',
      icon: Icons.business_outlined,
      iconFilled: Icons.business,
      label: 'Departments',
      access: _Access.hrAndManager,
    ),
    (
      path: '/shifts',
      icon: Icons.calendar_month_outlined,
      iconFilled: Icons.calendar_month,
      label: 'Shifts',
      access: _Access.hrAndManager,
    ),
    (
      path: '/dashboard',
      icon: Icons.dashboard_outlined,
      iconFilled: Icons.dashboard,
      label: 'Dashboard',
      access: _Access.hrOnly,
    ),
    (
      path: '/audit',
      icon: Icons.history_edu_outlined,
      iconFilled: Icons.history_edu,
      label: 'Audit',
      access: _Access.hrOnly,
    ),
    (
      path: '/notifications',
      icon: Icons.notifications_outlined,
      iconFilled: Icons.notifications,
      label: 'Alerts',
      access: _Access.all,
    ),
    (
      path: '/profile',
      icon: Icons.account_circle_outlined,
      iconFilled: Icons.account_circle,
      label: 'Profile',
      access: _Access.all,
    ),
  ];

  static List<_Dest> _visibleFor(UserRole role) {
    return _destinations.where((d) {
      return switch (d.access) {
        _Access.all          => true,
        _Access.hrAndManager => role == UserRole.hrAdmin || role == UserRole.manager,
        _Access.hrOnly       => role == UserRole.hrAdmin,
      };
    }).toList();
  }

  String _title(String location) => switch (location) {
        '/employees'               => 'Employee Directory',
        '/departments'             => 'Departments',
        '/leave'                   => 'Leave Requests',
        '/shifts'                  => 'Shift Schedule',
        '/payroll'                 => 'Payslips',
        '/expenses'                => 'Expense Claims',
        '/performance'             => 'Performance Reviews',
        '/onboarding'              => 'Onboarding',
        '/dashboard'               => 'HR Dashboard',
        '/audit'                   => 'Audit Logs',
        '/notifications'           => 'Notifications',
        '/profile/change-password' => 'Change Password',
        '/profile'                 => 'My Profile',
        _                          => 'Attendance',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user   = ref.watch(currentUserProvider);
    final role   = user?.role ?? UserRole.employee;
    final unread = ref.watch(unreadNotificationsProvider).value?.length ?? 0;

    final location = GoRouterState.of(context).matchedLocation;
    final dests    = _visibleFor(role);

    Widget iconFor(_Dest d, {bool selected = false}) {
      final icon = Icon(selected ? d.iconFilled : d.icon);
      if (d.path == '/notifications' && unread > 0) {
        return Badge(label: Text('$unread'), child: icon);
      }
      return icon;
    }

    final selectedIndex = () {
      final i = dests.indexWhere((d) => location.startsWith(d.path));
      return i < 0 ? 0 : i;
    }();

    void navigateTo(String path) => context.go(path);
    void signOut() => ref.read(loginControllerProvider.notifier).signOut();

    return LayoutBuilder(builder: (ctx, constraints) {
      final w = constraints.maxWidth;

      // ── Desktop (≥ 1200px) ──────────────────────────────────────────
      if (w >= 1200) {
        return Scaffold(
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ExtendedSidebar(
                dests:      dests,
                location:   location,
                iconFor:    iconFor,
                user:       user,
                onNavigate: navigateTo,
                onSignOut:  signOut,
              ),
              Expanded(
                child: Scaffold(
                  appBar: PreferredSize(
                    preferredSize: const Size.fromHeight(64),
                    child: _DesktopTopBar(title: _title(location), user: user),
                  ),
                  body: child,
                ),
              ),
            ],
          ),
        );
      }

      // ── Tablet (720–1199px) ─────────────────────────────────────────
      if (w >= 720) {
        return Scaffold(
          appBar: _buildAppBar(context, ref, location, user),
          body: Row(
            children: [
              NavigationRail(
                selectedIndex: selectedIndex,
                onDestinationSelected: (i) => navigateTo(dests[i].path),
                labelType: NavigationRailLabelType.all,
                useIndicator: true,
                minWidth: 72,
                destinations: [
                  for (final d in dests)
                    NavigationRailDestination(
                      icon:         iconFor(d),
                      selectedIcon: iconFor(d, selected: true),
                      label:        Text(d.label),
                      padding:      const EdgeInsets.symmetric(vertical: 2),
                    ),
                ],
              ),
              const VerticalDivider(width: 0),
              Expanded(child: child),
            ],
          ),
        );
      }

      // ── Mobile (< 720px) ────────────────────────────────────────────
      // First 5 dests in the bottom nav; the rest go in the drawer.
      final bottomDests = dests.take(5).toList();
      final drawerDests = dests.skip(5).toList();

      final bottomIndex =
          selectedIndex < bottomDests.length ? selectedIndex : 0;

      return Scaffold(
        appBar: _buildAppBar(context, ref, location, user),
        drawer: drawerDests.isEmpty
            ? null
            : _MobileDrawer(
                dests:      drawerDests,
                location:   location,
                user:       user,
                iconFor:    iconFor,
                onNavigate: navigateTo,
              ),
        body: child,
        bottomNavigationBar: NavigationBar(
          selectedIndex: bottomIndex,
          onDestinationSelected: (i) => navigateTo(bottomDests[i].path),
          destinations: [
            for (final d in bottomDests)
              NavigationDestination(
                icon:         iconFor(d),
                selectedIcon: iconFor(d, selected: true),
                label:        d.label,
              ),
          ],
        ),
      );
    });
  }

  AppBar _buildAppBar(
    BuildContext context,
    WidgetRef ref,
    String location,
    dynamic user,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    return AppBar(
      title: Text(_title(location)),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Chip(
            avatar: CircleAvatar(
              radius: 10,
              backgroundColor: colorScheme.primary,
              child: Icon(Icons.person, color: colorScheme.onPrimary, size: 12),
            ),
            label: Text(user?.role.label ?? ''),
            visualDensity: VisualDensity.compact,
            backgroundColor: colorScheme.secondaryContainer,
            side: BorderSide.none,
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
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Extended sidebar
// ────────────────────────────────────────────────────────────────────────────

class _ExtendedSidebar extends ConsumerWidget {
  const _ExtendedSidebar({
    required this.dests,
    required this.location,
    required this.iconFor,
    required this.user,
    required this.onNavigate,
    required this.onSignOut,
  });

  final List<_Dest> dests;
  final String location;
  final Widget Function(_Dest, {bool selected}) iconFor;
  final dynamic user;
  final void Function(String) onNavigate;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme  = Theme.of(context).colorScheme;
    final profileAsync = ref.watch(profileProvider);

    final photoUrl    = profileAsync.value?.photoUrl;
    final displayName = profileAsync.value?.displayName ??
        user?.displayName ?? user?.email ?? '';
    final initials = displayName.isNotEmpty
        ? displayName
            .trim()
            .split(' ')
            .map((p) => p.isNotEmpty ? p[0] : '')
            .take(2)
            .join()
            .toUpperCase()
        : '?';

    return Container(
      width: 240,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        border: Border(
          right: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      child: Column(
        children: [
          // ── Brand header ───────────────────────────────────────────
          Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.people,
                    color: colorScheme.onPrimary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'HR System',
                    style:
                        Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                  ),
                ),
              ],
            ),
          ),

          Divider(color: colorScheme.outlineVariant, height: 1),

          // ── Nav items ──────────────────────────────────────────────
          Expanded(
            child: ListView(
              padding:
                  const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
              children: [
                for (final d in dests)
                  _SidebarTile(
                    dest:       d,
                    isSelected: location.startsWith(d.path),
                    icon:       iconFor(d,
                        selected: location.startsWith(d.path)),
                    onTap:      () => onNavigate(d.path),
                  ),
              ],
            ),
          ),

          Divider(color: colorScheme.outlineVariant, height: 1),

          // ── User footer ────────────────────────────────────────────
          InkWell(
            onTap: () => onNavigate('/profile'),
            borderRadius: BorderRadius.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundImage:
                        (photoUrl != null && photoUrl.isNotEmpty)
                            ? NetworkImage(photoUrl)
                            : null,
                    backgroundColor: colorScheme.primaryContainer,
                    child: (photoUrl == null || photoUrl.isEmpty)
                        ? Text(
                            initials,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onPrimaryContainer,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.labelLarge,
                        ),
                        Text(
                          user?.role.label ?? '',
                          style:
                              Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                  Tooltip(
                    message: 'Sign out',
                    child: IconButton(
                      icon: Icon(
                        Icons.logout,
                        size: 18,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      onPressed: onSignOut,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Sidebar tile
// ────────────────────────────────────────────────────────────────────────────

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.dest,
    required this.isSelected,
    required this.icon,
    required this.onTap,
  });

  final _Dest dest;
  final bool isSelected;
  final Widget icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap:        onTap,
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected
                  ? colorScheme.primaryContainer.withValues(alpha: 0.6)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                IconTheme(
                  data: IconThemeData(
                    color: isSelected
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                  child: icon,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    dest.label,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: isSelected
                              ? colorScheme.primary
                              : colorScheme.onSurfaceVariant,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Desktop top bar
// ────────────────────────────────────────────────────────────────────────────

class _DesktopTopBar extends StatelessWidget implements PreferredSizeWidget {
  const _DesktopTopBar({required this.title, required this.user});

  final String title;
  final dynamic user;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 32),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(
          bottom: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      child: Row(
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Spacer(),
          Chip(
            label: Text(user?.role.label ?? ''),
            visualDensity: VisualDensity.compact,
            backgroundColor: colorScheme.secondaryContainer,
            side: BorderSide.none,
          ),
        ],
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Mobile drawer
// ────────────────────────────────────────────────────────────────────────────

class _MobileDrawer extends StatelessWidget {
  const _MobileDrawer({
    required this.dests,
    required this.location,
    required this.user,
    required this.iconFor,
    required this.onNavigate,
  });

  final List<_Dest> dests;
  final String location;
  final dynamic user;
  final Widget Function(_Dest, {bool selected}) iconFor;
  final void Function(String) onNavigate;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(color: colorScheme.primary),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  user?.displayName ?? user?.email ?? 'HR System',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  user?.role.label ?? '',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          for (final d in dests)
            ListTile(
              leading: iconFor(d, selected: location.startsWith(d.path)),
              title: Text(d.label),
              selected: location.startsWith(d.path),
              selectedTileColor:
                  colorScheme.primaryContainer.withValues(alpha: 0.3),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              onTap: () {
                Navigator.pop(context);
                onNavigate(d.path);
              },
            ),
        ],
      ),
    );
  }
}
