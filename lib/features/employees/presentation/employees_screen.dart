import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_shimmer.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../auth/domain/user_permissions.dart';
import '../domain/employee.dart';
import 'employee_filter_controller.dart';
import 'employees_providers.dart';

/// Employee directory: search, filter, cursor pagination
/// (Practice Task 2 UI).
class EmployeesScreen extends ConsumerStatefulWidget {
  const EmployeesScreen({super.key});

  @override
  ConsumerState<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends ConsumerState<EmployeesScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _resetFilters() {
    _searchController.clear();
    ref.read(employeeFilterProvider.notifier).reset();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final departments = ref.watch(departmentsProvider);
    final filter = ref.watch(employeeFilterProvider);
    final directory = ref.watch(employeesDirectoryProvider);

    // Regular employees have no access to the full directory.
    if (user != null && !user.canViewFullDirectory) {
      return const Center(
        child: Text(
          'The employee directory is restricted to HR and managers.',
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search by name',
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                  isDense: true,
                  suffixIcon: filter.search.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: _resetFilters,
                        ),
                ),
                onSubmitted: (value) => ref
                    .read(employeeFilterProvider.notifier)
                    .setSearch(value),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: departments.maybeWhen(
                      data: (list) => DropdownButtonFormField<String?>(
                        initialValue: filter.departmentId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Department',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text('All departments'),
                          ),
                          ...list.map(
                            (d) => DropdownMenuItem(
                              value: d.id,
                              child: Text(d.name),
                            ),
                          ),
                        ],
                        onChanged: (value) => ref
                            .read(employeeFilterProvider.notifier)
                            .setDepartment(value),
                      ),
                      orElse: () => const SizedBox.shrink(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<EmploymentType?>(
                      initialValue: filter.employmentType,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Employment',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('All types'),
                        ),
                        ...EmploymentType.values.map(
                          (t) => DropdownMenuItem(
                            value: t,
                            child: Text(t.name),
                          ),
                        ),
                      ],
                      onChanged: (value) => ref
                          .read(employeeFilterProvider.notifier)
                          .setEmploymentType(value),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: directory.when(
            loading: () => const LoadingShimmer(),
            error: (error, _) => ErrorView(
              message: error is Failure ? error.message : 'Failed to load.',
              onRetry: () =>
                  ref.invalidate(employeesDirectoryProvider),
            ),
            data: (state) {
              if (state.employees.isEmpty) {
                return EmptyStateView(
                  message: filter.isDefault
                      ? 'No employees found.'
                      : 'No employees match the current filters.',
                  onReset: filter.isDefault ? null : _resetFilters,
                );
              }
              return NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification.metrics.pixels >
                      notification.metrics.maxScrollExtent - 320) {
                    ref
                        .read(employeesDirectoryProvider.notifier)
                        .loadMore();
                  }
                  return false;
                },
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: state.employees.length + 1,
                  itemBuilder: (context, index) {
                    if (index == state.employees.length) {
                      return Padding(
                        padding: const EdgeInsets.all(16),
                        child: Center(
                          child: state.isLoadingMore
                              ? const CircularProgressIndicator(strokeWidth: 2)
                              : state.hasMore
                                  ? const Text('Scroll for more')
                                  : const Text('End of directory'),
                        ),
                      );
                    }
                    final employee = state.employees[index];
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Text(
                            employee.firstName.isNotEmpty
                                ? employee.firstName[0]
                                : '?',
                          ),
                        ),
                        title: Text(employee.fullName),
                        subtitle: Text(
                          '${employee.jobTitle} · hired '
                          '${formatDate(employee.hireDate)}',
                        ),
                        trailing: _StatusChip(status: employee.status),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final EmployeeStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      EmployeeStatus.active => Colors.green,
      EmployeeStatus.onLeave => Colors.orange,
      EmployeeStatus.terminated => Colors.grey,
    };
    return Chip(
      label: Text(status.name),
      labelStyle: const TextStyle(fontSize: 11),
      backgroundColor: color.withValues(alpha: 0.15),
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }
}
