import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../features/auth/domain/user.dart';
import '../../features/auth/presentation/auth_providers.dart';
import '../../features/notifications/presentation/notification_providers.dart';
import '../../features/profile/presentation/profile_providers.dart';
import '../theme/app_theme.dart';

// ══════════════════════════════════════════════════════════════════════════════
//  60 / 30 / 10  color rule applied to the shell
//
//  60%  Cloud White  #F8FAFC  → content area, card backgrounds
//  30%  Cobalt       #2563EB  → sidebar, top bar, navigation chrome
//  10%  Sunshine     #F59E0B  → active destination pill, primary CTA badge
// ══════════════════════════════════════════════════════════════════════════════

// ── Palette shorthands used only inside this file ─────────────────────────────
const _cobalt        = AppColors.cobalt;        // #2563EB  (kept from AppColors)
const _cobaltDark    = AppColors.cobaltDark;    // deeper press state
const _cobaltOnText  = Color(0xFFFFFFFF);       // text / icons on cobalt bg
const _cobaltSubtle  = Color(0xFF93B4F7);       // muted icons / labels on cobalt
const _sunshine      = AppColors.sunshine;      // #F59E0B  active pill bg
const _sunshineText  = AppColors.sunshineOnBtn; // dark text on sunshine pill

// ── Destination table ──────────────────────────────────────────────────────────

enum _Access { all, hrAndManager, hrOnly }

typedef _Dest = ({
  String path,
  IconData icon,
  IconData iconFilled,
  String label,
  String group,
  _Access access,
});

const _destinations = <_Dest>[
  // ── Everyone ────────────────────────────────────────────────────────────
  (
    path: '/attendance', icon: Icons.fact_check_outlined,
    iconFilled: Icons.fact_check, label: 'Attendance',
    group: 'My Work', access: _Access.all,
  ),
  (
    path: '/leave', icon: Icons.beach_access_outlined,
    iconFilled: Icons.beach_access, label: 'Leave',
    group: 'My Work', access: _Access.all,
  ),
  (
    path: '/payroll', icon: Icons.payments_outlined,
    iconFilled: Icons.payments, label: 'Payroll',
    group: 'My Work', access: _Access.all,
  ),
  (
    path: '/expenses', icon: Icons.receipt_long_outlined,
    iconFilled: Icons.receipt_long, label: 'Expenses',
    group: 'My Work', access: _Access.all,
  ),
  (
    path: '/performance', icon: Icons.bar_chart_outlined,
    iconFilled: Icons.bar_chart, label: 'Performance',
    group: 'My Work', access: _Access.all,
  ),
  (
    path: '/onboarding', icon: Icons.checklist_outlined,
    iconFilled: Icons.checklist, label: 'Onboarding',
    group: 'My Work', access: _Access.all,
  ),
  // ── HR + Manager ────────────────────────────────────────────────────────
  (
    path: '/employees', icon: Icons.people_outline,
    iconFilled: Icons.people, label: 'Directory',
    group: 'HR Tools', access: _Access.hrAndManager,
  ),
  (
    path: '/departments', icon: Icons.business_outlined,
    iconFilled: Icons.business, label: 'Departments',
    group: 'HR Tools', access: _Access.hrAndManager,
  ),
  (
    path: '/shifts', icon: Icons.calendar_month_outlined,
    iconFilled: Icons.calendar_month, label: 'Shifts',
    group: 'HR Tools', access: _Access.hrAndManager,
  ),
  // ── HR Admin only ───────────────────────────────────────────────────────
  (
    path: '/dashboard', icon: Icons.dashboard_outlined,
    iconFilled: Icons.dashboard, label: 'Dashboard',
    group: 'Admin', access: _Access.hrOnly,
  ),
  (
    path: '/audit', icon: Icons.history_edu_outlined,
    iconFilled: Icons.history_edu, label: 'Audit',
    group: 'Admin', access: _Access.hrOnly,
  ),
  // ── Utility ─────────────────────────────────────────────────────────────
  (
    path: '/notifications', icon: Icons.notifications_outlined,
    iconFilled: Icons.notifications, label: 'Alerts',
    group: 'Account', access: _Access.all,
  ),
  (
    path: '/profile', icon: Icons.account_circle_outlined,
    iconFilled: Icons.account_circle, label: 'Profile',
    group: 'Account', access: _Access.all,
  ),
];

List<_Dest> _visibleFor(UserRole role) => _destinations.where((d) {
      return switch (d.access) {
        _Access.all          => true,
        _Access.hrAndManager => role == UserRole.hrAdmin || role == UserRole.manager,
        _Access.hrOnly       => role == UserRole.hrAdmin,
      };
    }).toList();

String _pageTitle(String location) => switch (location) {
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

// ══════════════════════════════════════════════════════════════════════════════
//  AppShell
// ══════════════════════════════════════════════════════════════════════════════

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final role = user?.role ?? UserRole.employee;

    // Guard: provider may be loading or in error (Firestore offline).
    // maybeWhen ensures the badge never crashes the shell.
    final unread = ref.watch(unreadNotificationsProvider).maybeWhen(
      data: (list) => list.length,
      orElse: () => 0,
    );

    final location = GoRouterState.of(context).matchedLocation;
    final dests    = _visibleFor(role);

    // Build the icon for a destination, with optional unread badge.
    Widget iconFor(_Dest d, {bool selected = false}) {
      final base = Icon(selected ? d.iconFilled : d.icon);
      if (d.path == '/notifications' && unread > 0) {
        return Badge(label: Text('$unread'), child: base);
      }
      return base;
    }

    final selectedIndex = () {
      final i = dests.indexWhere((d) => location.startsWith(d.path));
      return i < 0 ? 0 : i;
    }();

    void go(String path) => context.go(path);
    void signOut() => ref.read(loginControllerProvider.notifier).signOut();

    return LayoutBuilder(builder: (ctx, constraints) {
      final w = constraints.maxWidth;

      // ── Desktop ≥ 1200 px ─────────────────────────────────────────────
      if (w >= 1200) {
        return Scaffold(
          backgroundColor: AppColors.cloudWhite,
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Sidebar(
                dests:    dests,
                location: location,
                iconFor:  iconFor,
                user:     user,
                onGo:     go,
                onSignOut: signOut,
                ref:      ref,
              ),
              Expanded(
                child: Column(
                  children: [
                    _TopBar(title: _pageTitle(location), user: user),
                    Expanded(
                      child: ColoredBox(
                        color: AppColors.cloudWhite,
                        child: child,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }

      // ── Tablet 720–1199 px ────────────────────────────────────────────
      if (w >= 720) {
        return Scaffold(
          backgroundColor: AppColors.cloudWhite,
          appBar: _buildAppBar(context, ref, location, user, unread),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TabletRail(
                dests:         dests,
                selectedIndex: selectedIndex,
                iconFor:       iconFor,
                onSelect:      (i) => go(dests[i].path),
              ),
              const VerticalDivider(width: 1, thickness: 1),
              Expanded(child: child),
            ],
          ),
        );
      }

      // ── Mobile < 720 px ───────────────────────────────────────────────
      final bottomDests = dests.take(5).toList();
      final drawerDests = dests.skip(5).toList();
      final bottomIndex =
          selectedIndex < bottomDests.length ? selectedIndex : 0;

      return Scaffold(
        backgroundColor: AppColors.cloudWhite,
        appBar: _buildAppBar(context, ref, location, user, unread),
        drawer: drawerDests.isEmpty
            ? null
            : _MobileDrawer(
                dests:    drawerDests,
                location: location,
                user:     user,
                iconFor:  iconFor,
                onGo:     go,
                ref:      ref,
                onSignOut: signOut,
              ),
        body: child,
        bottomNavigationBar: _MobileBottomNav(
          dests:         bottomDests,
          selectedIndex: bottomIndex,
          iconFor:       iconFor,
          onSelect:      (i) => go(bottomDests[i].path),
        ),
      );
    });
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    WidgetRef ref,
    String location,
    dynamic user,
    int unread,
  ) {
    return PreferredSize(
      preferredSize: const Size.fromHeight(60),
      child: _MobileTopBar(
        title:   _pageTitle(location),
        user:    user,
        unread:  unread,
        onSignOut: () =>
            ref.read(loginControllerProvider.notifier).signOut(),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
//  Desktop sidebar  (30% Cobalt surface)
// ══════════════════════════════════════════════════════════════════════════════

class _Sidebar extends ConsumerWidget {
  const _Sidebar({
    required this.dests,
    required this.location,
    required this.iconFor,
    required this.user,
    required this.onGo,
    required this.onSignOut,
    required this.ref,
  });

  final List<_Dest> dests;
  final String location;
  final Widget Function(_Dest, {bool selected}) iconFor;
  final dynamic user;
  final void Function(String) onGo;
  final VoidCallback onSignOut;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context, WidgetRef widgetRef) {
    final profileAsync = widgetRef.watch(profileProvider);

    // Guard: profile may be loading (skeleton) or in error (Firestore
    // offline). Fall back to auth-layer values so the sidebar never crashes.
    final photoUrl     = profileAsync.when(data: (p) => p?.photoUrl,    loading: () => null, error: (e, _) => null);
    final displayName  = profileAsync.when(data: (p) => p?.displayName, loading: () => null, error: (e, _) => null)
        ?? user?.displayName ?? user?.email ?? '';
    final initials = _initials(displayName);

    // Group destinations by their 'group' label.
    final groups = <String, List<_Dest>>{};
    for (final d in dests) {
      groups.putIfAbsent(d.group, () => []).add(d);
    }

    return Container(
      width: 256,
      color: _cobalt,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Brand mark ──────────────────────────────────────────────
          const _SidebarBrand(),

          // ── Nav items ───────────────────────────────────────────────
          Expanded(
            child: Scrollbar(
              thumbVisibility: false,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                children: [
                  for (final entry in groups.entries) ...[
                    _SidebarGroupLabel(label: entry.key),
                    for (final d in entry.value)
                      _SidebarTile(
                        dest:       d,
                        isSelected: location.startsWith(d.path),
                        icon:       iconFor(d,
                            selected: location.startsWith(d.path)),
                        onTap:      () => onGo(d.path),
                      ),
                    const SizedBox(height: 4),
                  ],
                ],
              ),
            ),
          ),

          // ── User card ───────────────────────────────────────────────
          _SidebarUserCard(
            photoUrl:    photoUrl,
            displayName: displayName,
            roleLabel:   user?.role.label ?? '',
            initials:    initials,
            onProfile:   () => onGo('/profile'),
            onSignOut:   onSignOut,
          ),
        ],
      ),
    );
  }
}

// ── Brand mark ────────────────────────────────────────────────────────────────

class _SidebarBrand extends StatelessWidget {
  const _SidebarBrand();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: _cobaltDark,
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: _sunshine,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.people_rounded,
              color: _sunshineText,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Text(
            'HR System',
            style: GoogleFonts.poppins(
              color: _cobaltOnText,
              fontSize: 17,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Group label ───────────────────────────────────────────────────────────────

class _SidebarGroupLabel extends StatelessWidget {
  const _SidebarGroupLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 4),
      child: Text(
        label.toUpperCase(),
        style: GoogleFonts.inter(
          color: _cobaltSubtle,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

// ── Nav tile ──────────────────────────────────────────────────────────────────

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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: isSelected
              ? _sunshine
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            hoverColor: isSelected
                ? Colors.transparent
                : Colors.white.withValues(alpha: 0.07),
            splashColor: Colors.white.withValues(alpha: 0.1),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  IconTheme(
                    data: IconThemeData(
                      color: isSelected ? _sunshineText : _cobaltOnText,
                      size: 18,
                    ),
                    child: icon,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    dest.label,
                    style: GoogleFonts.inter(
                      color: isSelected ? _sunshineText : _cobaltOnText,
                      fontSize: 14,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── User footer card ──────────────────────────────────────────────────────────

class _SidebarUserCard extends StatelessWidget {
  const _SidebarUserCard({
    required this.photoUrl,
    required this.displayName,
    required this.roleLabel,
    required this.initials,
    required this.onProfile,
    required this.onSignOut,
  });

  final String? photoUrl;
  final String displayName;
  final String roleLabel;
  final String initials;
  final VoidCallback onProfile;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _cobaltDark,
        border: Border(
          top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onProfile,
          hoverColor: Colors.white.withValues(alpha: 0.05),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundImage: (photoUrl != null && photoUrl!.isNotEmpty)
                      ? NetworkImage(photoUrl!)
                      : null,
                  backgroundColor: _sunshine,
                  child: (photoUrl == null || photoUrl!.isEmpty)
                      ? Text(
                          initials,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _sunshineText,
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
                        style: GoogleFonts.inter(
                          color: _cobaltOnText,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        roleLabel,
                        style: GoogleFonts.inter(
                          color: _cobaltSubtle,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Tooltip(
                  message: 'Sign out',
                  child: IconButton(
                    icon: const Icon(Icons.logout_rounded,
                        size: 17, color: _cobaltSubtle),
                    onPressed: onSignOut,
                    visualDensity: VisualDensity.compact,
                    hoverColor: Colors.white.withValues(alpha: 0.08),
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

// ══════════════════════════════════════════════════════════════════════════════
//  Desktop top bar
// ══════════════════════════════════════════════════════════════════════════════

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, required this.user});

  final String title;
  final dynamic user;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 32),
      decoration: BoxDecoration(
        color: AppColors.cloudWhiteCard,
        border: Border(
          bottom: BorderSide(color: AppColors.outlineVariant),
        ),
      ),
      child: Row(
        children: [
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.onSurface,
            ),
          ),
          const Spacer(),
          // Role badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.cobaltMuted,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              user?.role.label ?? '',
              style: GoogleFonts.inter(
                color: _cobalt,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
//  Tablet rail  (Cobalt background, Sunshine indicator)
// ══════════════════════════════════════════════════════════════════════════════

class _TabletRail extends StatelessWidget {
  const _TabletRail({
    required this.dests,
    required this.selectedIndex,
    required this.iconFor,
    required this.onSelect,
  });

  final List<_Dest> dests;
  final int selectedIndex;
  final Widget Function(_Dest, {bool selected}) iconFor;
  final void Function(int) onSelect;

  @override
  Widget build(BuildContext context) {
    // NavigationRail has no built-in scroll. Wrap it in a SingleChildScrollView
    // so it doesn't overflow when the viewport is shorter than the rail's
    // intrinsic height (e.g. short browser windows or small tablet screens).
    return Container(
      color: _cobalt,
      child: SingleChildScrollView(
        child: IntrinsicHeight(
          child: NavigationRail(
            backgroundColor: Colors.transparent,
            selectedIndex: selectedIndex,
            onDestinationSelected: onSelect,
            labelType: NavigationRailLabelType.all,
            useIndicator: true,
            indicatorColor: _sunshine,
            selectedIconTheme:
                const IconThemeData(color: _sunshineText, size: 20),
            unselectedIconTheme: IconThemeData(
                color: _cobaltOnText.withValues(alpha: 0.6), size: 20),
            selectedLabelTextStyle: GoogleFonts.inter(
              color: _cobaltOnText,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
            unselectedLabelTextStyle: GoogleFonts.inter(
              color: _cobaltOnText.withValues(alpha: 0.55),
              fontSize: 11,
            ),
            destinations: [
              for (final d in dests)
                NavigationRailDestination(
                  icon: iconFor(d),
                  selectedIcon: iconFor(d, selected: true),
                  label: Text(d.label),
                  padding: const EdgeInsets.symmetric(vertical: 2),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
//  Mobile top bar
// ══════════════════════════════════════════════════════════════════════════════

class _MobileTopBar extends StatelessWidget {
  const _MobileTopBar({
    required this.title,
    required this.user,
    required this.unread,
    required this.onSignOut,
  });

  final String title;
  final dynamic user;
  final int unread;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: _cobalt,
      foregroundColor: _cobaltOnText,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      titleSpacing: 0,
      leading: Builder(
        builder: (ctx) => IconButton(
          icon: const Icon(Icons.menu_rounded, color: _cobaltOnText),
          tooltip: 'Open menu',
          onPressed: () => Scaffold.of(ctx).openDrawer(),
        ),
      ),
      title: Text(
        title,
        style: GoogleFonts.poppins(
          color: _cobaltOnText,
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
      ),
      actions: [
        if (unread > 0)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Badge(
              label: Text('$unread'),
              child: const Icon(Icons.notifications_outlined,
                  color: _cobaltOnText),
            ),
          ),
        IconButton(
          icon: const Icon(Icons.logout_rounded, color: _cobaltSubtle),
          tooltip: 'Sign out',
          onPressed: onSignOut,
        ),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
//  Mobile bottom nav
// ══════════════════════════════════════════════════════════════════════════════

class _MobileBottomNav extends StatelessWidget {
  const _MobileBottomNav({
    required this.dests,
    required this.selectedIndex,
    required this.iconFor,
    required this.onSelect,
  });

  final List<_Dest> dests;
  final int selectedIndex;
  final Widget Function(_Dest, {bool selected}) iconFor;
  final void Function(int) onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cloudWhiteCard,
        border: Border(
          top: BorderSide(color: AppColors.outlineVariant),
        ),
        boxShadow: [
          BoxShadow(
            color: _cobalt.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: NavigationBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        selectedIndex: selectedIndex,
        onDestinationSelected: onSelect,
        indicatorColor: AppColors.cobaltMuted,
        destinations: [
          for (final d in dests)
            NavigationDestination(
              icon:         IconTheme(
                data: IconThemeData(color: AppColors.onSurfaceVariant, size: 22),
                child: iconFor(d),
              ),
              selectedIcon: IconTheme(
                data: const IconThemeData(color: _cobalt, size: 22),
                child: iconFor(d, selected: true),
              ),
              label: d.label,
            ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
//  Mobile drawer
// ══════════════════════════════════════════════════════════════════════════════

class _MobileDrawer extends StatelessWidget {
  const _MobileDrawer({
    required this.dests,
    required this.location,
    required this.user,
    required this.iconFor,
    required this.onGo,
    required this.ref,
    required this.onSignOut,
  });

  final List<_Dest> dests;
  final String location;
  final dynamic user;
  final Widget Function(_Dest, {bool selected}) iconFor;
  final void Function(String) onGo;
  final WidgetRef ref;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider);
    final photoUrl = profileAsync.when(
      data: (p) => p?.photoUrl,
      loading: () => null,
      error: (e, _) => null,
    );
    final displayName = (profileAsync.when(
          data: (p) => p?.displayName,
          loading: () => null,
          error: (e, _) => null,
        ) ??
        user?.displayName ??
        user?.email ??
        '');
    final initials = _initials(displayName);

    return Drawer(
      backgroundColor: _cobalt,
      shape: const RoundedRectangleBorder(),
      child: Column(
        children: [
          // ── Header ──────────────────────────────────────────────────
          Container(
            color: _cobaltDark,
            padding: EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + 20,
              left: 20,
              right: 20,
              bottom: 20,
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: _sunshine,
                  backgroundImage: (photoUrl != null && photoUrl.isNotEmpty)
                      ? NetworkImage(photoUrl)
                      : null,
                  child: (photoUrl == null || photoUrl.isEmpty)
                      ? Text(
                          initials,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _sunshineText,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          color: _cobaltOnText,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        user?.role.label ?? '',
                        style: GoogleFonts.inter(
                          color: _cobaltSubtle,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── Drawer items ────────────────────────────────────────────
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              children: [
                for (final d in dests)
                  _DrawerTile(
                    dest:       d,
                    isSelected: location.startsWith(d.path),
                    icon:       iconFor(d,
                        selected: location.startsWith(d.path)),
                    onTap: () {
                      Navigator.of(context).pop();
                      onGo(d.path);
                    },
                  ),
              ],
            ),
          ),

          // ── Sign out footer ─────────────────────────────────────────
          Container(
            decoration: BoxDecoration(
              color: _cobaltDark,
              border: Border(
                top: BorderSide(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            child: ListTile(
              leading: const Icon(Icons.logout_rounded,
                  color: _cobaltSubtle, size: 20),
              title: Text(
                'Sign out',
                style: GoogleFonts.inter(
                  color: _cobaltSubtle,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              onTap: () {
                Navigator.of(context).pop();
                onSignOut();
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawerTile extends StatelessWidget {
  const _DrawerTile({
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
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      margin: const EdgeInsets.symmetric(vertical: 1),
      decoration: BoxDecoration(
        color: isSelected ? _sunshine : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: ListTile(
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        leading: IconTheme(
          data: IconThemeData(
            color: isSelected ? _sunshineText : _cobaltOnText,
            size: 20,
          ),
          child: icon,
        ),
        title: Text(
          dest.label,
          style: GoogleFonts.inter(
            color: isSelected ? _sunshineText : _cobaltOnText,
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
        onTap: onTap,
        hoverColor: Colors.white.withValues(alpha: 0.07),
        splashColor: Colors.white.withValues(alpha: 0.1),
      ),
    );
  }
}

// ── Utilities ─────────────────────────────────────────────────────────────────

String _initials(String name) {
  if (name.trim().isEmpty) return '?';
  return name
      .trim()
      .split(' ')
      .where((p) => p.isNotEmpty)
      .map((p) => p[0])
      .take(2)
      .join()
      .toUpperCase();
}
