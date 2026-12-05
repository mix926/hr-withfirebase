import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/error_view.dart';
import '../../auth/domain/user_permissions.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../departments/presentation/departments_providers.dart';
import '../domain/employee.dart';
import 'employee_edit_screen.dart';
import 'employees_providers.dart';

/// Full employee profile view.
///
/// HR admins see an Edit FAB that opens [EmployeeEditScreen].
class EmployeeDetailScreen extends ConsumerStatefulWidget {
  const EmployeeDetailScreen({super.key, required this.employeeId});

  final String employeeId;

  @override
  ConsumerState<EmployeeDetailScreen> createState() =>
      _EmployeeDetailScreenState();
}

class _EmployeeDetailScreenState extends ConsumerState<EmployeeDetailScreen> {
  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final canEdit = user?.canEditEmployeeProfiles ?? false;
    final employeeAsync = ref.watch(employeeDetailProvider(widget.employeeId));

    return Scaffold(
      appBar: AppBar(title: const Text('Employee Profile')),
      floatingActionButton: canEdit
          ? FloatingActionButton(
              onPressed: () => _openEdit(employeeAsync.value),
              tooltip: 'Edit employee',
              child: const Icon(Icons.edit),
            )
          : null,
      body: employeeAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorView(
          message:
              error is Failure ? error.message : 'Failed to load employee.',
          onRetry: () => ref.invalidate(
            employeeDetailProvider(widget.employeeId),
          ),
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

class _ProfileBody extends ConsumerWidget {
  const _ProfileBody({required this.employee});

  final Employee employee;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final departments = ref.watch(departmentsStreamProvider);
    final managerAsync =
        employee.managerId != null && employee.managerId!.isNotEmpty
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

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: _AvatarWidget(employee: employee),
          ),
          const SizedBox(height: 20),
          Center(
            child: Text(
              employee.fullName,
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
          ),
          Center(
            child: Text(
              employee.jobTitle,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.secondary,
                  ),
            ),
          ),
          const SizedBox(height: 8),
          Center(child: _StatusBadge(status: employee.status)),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 8),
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
          _InfoRow(
            icon: Icons.work_outline,
            label: 'Employment type',
            value: _formatEmploymentType(employee.employmentType),
          ),
          _InfoRow(
            icon: Icons.calendar_today_outlined,
            label: 'Hire date',
            value: formatDate(employee.hireDate),
          ),
          if (managerName != null)
            _InfoRow(
              icon: Icons.person_outline,
              label: 'Manager',
              value: managerName,
            ),
        ],
      ),
    );
  }

  String _formatEmploymentType(EmploymentType type) {
    return switch (type) {
      EmploymentType.fullTime => 'Full-time',
      EmploymentType.partTime => 'Part-time',
      EmploymentType.contract => 'Contract',
      EmploymentType.probation => 'Probation',
    };
  }
}

class _AvatarWidget extends StatelessWidget {
  const _AvatarWidget({required this.employee});

  final Employee employee;

  @override
  Widget build(BuildContext context) {
    final initials = '${employee.firstName.isNotEmpty ? employee.firstName[0] : ''}'
        '${employee.lastName.isNotEmpty ? employee.lastName[0] : ''}';

    if (employee.photoUrl != null && employee.photoUrl!.isNotEmpty) {
      return CircleAvatar(
        radius: 56,
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: ClipOval(
          child: CachedNetworkImage(
            imageUrl: employee.photoUrl!,
            width: 112,
            height: 112,
            fit: BoxFit.cover,
            placeholder: (context, url) =>
                const CircularProgressIndicator(strokeWidth: 2),
            errorWidget: (context, url, error) => Text(
              initials.toUpperCase(),
              style: const TextStyle(fontSize: 32),
            ),
          ),
        ),
      );
    }

    return CircleAvatar(
      radius: 56,
      child: Text(
        initials.toUpperCase(),
        style: const TextStyle(fontSize: 32),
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
      EmployeeStatus.active => ('Active', Colors.green),
      EmployeeStatus.onLeave => ('On Leave', Colors.orange),
      EmployeeStatus.terminated => ('Terminated', Colors.grey),
    };

    return Chip(
      label: Text(label),
      backgroundColor: color.withValues(alpha: 0.15),
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.secondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.secondary,
                      ),
                ),
                Text(value, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
