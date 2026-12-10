import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../../auth/domain/user_permissions.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../departments/presentation/departments_providers.dart';
import '../domain/employee.dart';
import 'employee_edit_screen.dart';
import 'employees_providers.dart';

class EmployeeDetailScreen extends ConsumerStatefulWidget {
  const EmployeeDetailScreen({super.key, required this.employeeId});

  final String employeeId;

  @override
  ConsumerState<EmployeeDetailScreen> createState() =>
      _EmployeeDetailScreenState();
}

class _EmployeeDetailScreenState
    extends ConsumerState<EmployeeDetailScreen> {
  @override
  Widget build(BuildContext context) {
    final user       = ref.watch(currentUserProvider);
    final canEdit    = user?.canEditEmployeeProfiles ?? false;
    final empAsync   = ref.watch(employeeDetailProvider(widget.employeeId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Employee Profile'),
        actions: [
          if (canEdit)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: FilledButton.tonalIcon(
                onPressed: () => _openEdit(empAsync.value),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Edit'),
              ),
            ),
        ],
      ),
      body: empAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
          message: e is Failure ? e.message : 'Failed to load employee.',
          onRetry: () =>
              ref.invalidate(employeeDetailProvider(widget.employeeId)),
        ),
        data: (employee) {
          if (employee == null) {
            return const ErrorView(message: 'Employee not found.');
          }
          return _ProfileBody(employee: employee);
        },
      ),
    );
  }

  void _openEdit(Employee? employee) {
    if (employee == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EmployeeEditScreen(employee: employee),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Profile body — 2-col on desktop, single-col on mobile
// ────────────────────────────────────────────────────────────────────────────

class _ProfileBody extends ConsumerWidget {
  const _ProfileBody({required this.employee});

  final Employee employee;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final departments = ref.watch(departmentsStreamProvider);
    final managerAsync = employee.managerId != null &&
            employee.managerId!.isNotEmpty
        ? ref.watch(employeeDetailProvider(employee.managerId!))
        : null;

    final departmentName = departments.maybeWhen(
      data: (list) {
        final match = list.where((d) => d.id == employee.departmentId);
        return match.isNotEmpty ? match.first.name : employee.departmentId;
      },
      orElse: () => employee.departmentId,
    );

    final managerName = managerAsync?.maybeWhen(
      data: (m) => m?.fullName,
      orElse: () => null,
    );

    final isDesktop = context.isDesktop;

    return SingleChildScrollView(
      padding: responsivePadding(context),
      child: ContentConstraint(
        child: isDesktop
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 300,
                    child: _IdentityCard(
                      employee: employee,
                      departmentName: departmentName,
                      managerName: managerName,
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: _DetailsCard(
                      employee: employee,
                      departmentName: departmentName,
                      managerName: managerName,
                    ),
                  ),
                ],
              )
            : Column(
                children: [
                  _IdentityCard(
                    employee: employee,
                    departmentName: departmentName,
                    managerName: managerName,
                  ),
                  const SizedBox(height: 20),
                  _DetailsCard(
                    employee: employee,
                    departmentName: departmentName,
                    managerName: managerName,
                  ),
                ],
              ),
      ),
    );
  }
}

// ── Left card: avatar + name + status ───────────────────────────────────────

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({
    required this.employee,
    required this.departmentName,
    required this.managerName,
  });

  final Employee employee;
  final String departmentName;
  final String? managerName;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _AvatarWidget(employee: employee, radius: 56),
            const SizedBox(height: 16),
            Text(
              employee.fullName,
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              employee.jobTitle,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            _StatusBadge(status: employee.status),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 12),
            _MiniInfoRow(
              icon: Icons.business_outlined,
              value: departmentName,
            ),
            const SizedBox(height: 8),
            _MiniInfoRow(
              icon: Icons.email_outlined,
              value: employee.email,
            ),
            if (managerName != null) ...[
              const SizedBox(height: 8),
              _MiniInfoRow(
                icon: Icons.person_outline,
                value: managerName!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Right card: detailed info rows ──────────────────────────────────────────

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({
    required this.employee,
    required this.departmentName,
    required this.managerName,
  });

  final Employee employee;
  final String departmentName;
  final String? managerName;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Employment details',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 20),
            _InfoRow(
              icon: Icons.work_outline,
              label: 'Employment type',
              value: _formatType(employee.employmentType),
            ),
            _InfoRow(
              icon: Icons.calendar_today_outlined,
              label: 'Hire date',
              value: formatDate(employee.hireDate),
            ),
            _InfoRow(
              icon: Icons.business_outlined,
              label: 'Department',
              value: departmentName,
            ),
            _InfoRow(
              icon: Icons.email_outlined,
              label: 'Email',
              value: employee.email,
            ),
            if (managerName != null)
              _InfoRow(
                icon: Icons.supervisor_account_outlined,
                label: 'Reports to',
                value: managerName!,
              ),
            _InfoRow(
              icon: Icons.badge_outlined,
              label: 'Employee ID',
              value: employee.id,
              isLast: true,
            ),
          ],
        ),
      ),
    );
  }

  String _formatType(EmploymentType t) => switch (t) {
        EmploymentType.fullTime  => 'Full-time',
        EmploymentType.partTime  => 'Part-time',
        EmploymentType.contract  => 'Contract',
        EmploymentType.probation => 'Probation',
      };
}

// ────────────────────────────────────────────────────────────────────────────
// Shared components
// ────────────────────────────────────────────────────────────────────────────

class _AvatarWidget extends StatelessWidget {
  const _AvatarWidget({required this.employee, required this.radius});

  final Employee employee;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final initials =
        '${employee.firstName.isNotEmpty ? employee.firstName[0] : ''}'
        '${employee.lastName.isNotEmpty ? employee.lastName[0] : ''}';

    if (employee.photoUrl != null && employee.photoUrl!.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundColor:
            Theme.of(context).colorScheme.surfaceContainerHighest,
        child: ClipOval(
          child: CachedNetworkImage(
            imageUrl: employee.photoUrl!,
            width: radius * 2,
            height: radius * 2,
            fit: BoxFit.cover,
            placeholder: (ctx, url) =>
                const CircularProgressIndicator(strokeWidth: 2),
            errorWidget: (ctx, url, err) => Text(
              initials.toUpperCase(),
              style: TextStyle(fontSize: radius * 0.5),
            ),
          ),
        ),
      );
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      child: Text(
        initials.toUpperCase(),
        style: TextStyle(
          fontSize: radius * 0.5,
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onPrimaryContainer,
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final EmployeeStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      EmployeeStatus.active     => ('Active',     const Color(0xFF10B981)),
      EmployeeStatus.onLeave    => ('On Leave',   const Color(0xFFF59E0B)),
      EmployeeStatus.terminated => ('Terminated', const Color(0xFF6B7280)),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isLast = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: colorScheme.primary),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(value, style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (!isLast) Divider(color: colorScheme.outlineVariant, height: 0),
      ],
    );
  }
}

class _MiniInfoRow extends StatelessWidget {
  const _MiniInfoRow({required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16,
            color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodySmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
