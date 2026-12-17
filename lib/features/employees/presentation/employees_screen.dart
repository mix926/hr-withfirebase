import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/failure.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_shimmer.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../../auth/domain/user_permissions.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/employee.dart';
import 'employee_filter_controller.dart';
import 'employees_providers.dart';

class EmployeesScreen extends ConsumerStatefulWidget {
  const EmployeesScreen({super.key});

  @override
  ConsumerState<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends ConsumerState<EmployeesScreen> {
  late final TextEditingController _searchCtrl;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _reset() {
    _searchCtrl.clear();
    ref.read(employeeFilterProvider.notifier).reset();
  }

  @override
  Widget build(BuildContext context, ) {
    final user = ref.watch(currentUserProvider);
    if (user != null && !user.canViewFullDirectory) {
      return const EmptyStateView(
        title: 'Access restricted',
        subtitle: 'The employee directory is restricted to HR and managers.',
      );
    }

    return SizedBox.expand(
      child: Column(
        children: [
          _FilterBar(searchCtrl: _searchCtrl, onReset: _reset),
          Expanded(child: _DirectoryBody(onReset: _reset)),
        ],
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Filter bar — horizontal on desktop, stacked on mobile
// ────────────────────────────────────────────────────────────────────────────

class _FilterBar extends ConsumerWidget {
  const _FilterBar({required this.searchCtrl, required this.onReset});

  final TextEditingController searchCtrl;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter      = ref.watch(employeeFilterProvider);
    final departments = ref.watch(departmentsProvider);
    final isDesktop   = context.isDesktop;

    final searchField = SizedBox(
      width: isDesktop ? 280 : double.infinity,
      child: TextField(
        controller: searchCtrl,
        decoration: InputDecoration(
          hintText: 'Search by name',
          prefixIcon: const Icon(Icons.search, size: 20),
          suffixIcon: filter.search.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: onReset,
                )
              : null,
          isDense: true,
        ),
        onSubmitted: (v) =>
            ref.read(employeeFilterProvider.notifier).setSearch(v),
      ),
    );

    final deptDropdown = departments.maybeWhen(
      data: (list) => _CompactDropdown<String?>(
        value: filter.departmentId,
        hint: 'All departments',
        items: [
          const DropdownMenuItem(value: null, child: Text('All departments')),
          ...list.map((d) => DropdownMenuItem(value: d.id, child: Text(d.name))),
        ],
        onChanged: (v) =>
            ref.read(employeeFilterProvider.notifier).setDepartment(v),
      ),
      orElse: () => const SizedBox.shrink(),
    );

    final typeDropdown = _CompactDropdown<EmploymentType?>(
      value: filter.employmentType,
      hint: 'All types',
      items: [
        const DropdownMenuItem(value: null, child: Text('All types')),
        ...EmploymentType.values.map((t) => DropdownMenuItem(
              value: t,
              child: Text(_formatType(t)),
            )),
      ],
      onChanged: (v) =>
          ref.read(employeeFilterProvider.notifier).setEmploymentType(v),
    );

    final statusDropdown = _CompactDropdown<EmployeeStatus?>(
      value: filter.status,
      hint: 'All statuses',
      items: [
        const DropdownMenuItem(value: null, child: Text('All statuses')),
        ...EmployeeStatus.values.map((s) => DropdownMenuItem(
              value: s,
              child: Text(_formatStatus(s)),
            )),
      ],
      onChanged: (v) =>
          ref.read(employeeFilterProvider.notifier).setStatus(v),
    );

    final resetBtn = !filter.isDefault
        ? TextButton.icon(
            onPressed: onReset,
            icon: const Icon(Icons.filter_list_off, size: 16),
            label: const Text('Clear'),
          )
        : const SizedBox.shrink();

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isDesktop ? 24 : 16,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      child: isDesktop
          ? Row(
              children: [
                searchField,
                const SizedBox(width: 12),
                deptDropdown,
                const SizedBox(width: 12),
                typeDropdown,
                const SizedBox(width: 12),
                statusDropdown,
                const SizedBox(width: 8),
                resetBtn,
              ],
            )
          : Column(
              children: [
                searchField,
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: deptDropdown),
                    const SizedBox(width: 8),
                    Expanded(child: typeDropdown),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(child: statusDropdown),
                    const SizedBox(width: 8),
                    resetBtn,
                  ],
                ),
              ],
            ),
    );
  }

  String _formatType(EmploymentType t) => switch (t) {
        EmploymentType.fullTime  => 'Full-time',
        EmploymentType.partTime  => 'Part-time',
        EmploymentType.contract  => 'Contract',
        EmploymentType.probation => 'Probation',
      };

  String _formatStatus(EmployeeStatus s) => switch (s) {
        EmployeeStatus.active     => 'Active',
        EmployeeStatus.onLeave    => 'On Leave',
        EmployeeStatus.terminated => 'Terminated',
      };
}

class _CompactDropdown<T> extends StatelessWidget {
  const _CompactDropdown({
    required this.value,
    required this.hint,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final String hint;
  final List<DropdownMenuItem<T>> items;
  final void Function(T?) onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 180,
      child: DropdownButtonFormField<T>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(
          hintText: hint,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
        ),
        items: items,
        onChanged: onChanged,
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Directory body
// ────────────────────────────────────────────────────────────────────────────

class _DirectoryBody extends ConsumerWidget {
  const _DirectoryBody({required this.onReset});

  final VoidCallback onReset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final directory = ref.watch(employeesDirectoryProvider);
    final filter    = ref.watch(employeeFilterProvider);
    final isDesktop = context.isDesktop;

    return directory.when(
      loading: () => const LoadingShimmer(),
      error: (e, _) => ErrorView(
        message: e is Failure ? e.message : 'Failed to load employees.',
        onRetry: () => ref.invalidate(employeesDirectoryProvider),
      ),
      data: (state) {
        if (state.employees.isEmpty) {
          return EmptyStateView(
            title: filter.isDefault
                ? 'No employees found'
                : 'No employees match the current filters',
            actionLabel: filter.isDefault ? null : 'Clear filters',
            onAction: filter.isDefault ? null : onReset,
          );
        }

        return NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.pixels > n.metrics.maxScrollExtent - 320) {
              ref.read(employeesDirectoryProvider.notifier).loadMore();
            }
            return false;
          },
          child: isDesktop
              ? _DataTableView(state: state)
              : _CardListView(state: state),
        );
      },
    );
  }
}

// ── Desktop DataTable view ───────────────────────────────────────────────────

class _DataTableView extends StatelessWidget {
  const _DataTableView({required this.state});

  final EmployeesDirectoryState state;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Card(
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                showCheckboxColumn: false,
                columns: const [
                  DataColumn(label: Text('EMPLOYEE')),
                  DataColumn(label: Text('JOB TITLE')),
                  DataColumn(label: Text('TYPE')),
                  DataColumn(label: Text('HIRE DATE')),
                  DataColumn(label: Text('STATUS')),
                ],
                rows: [
                  for (final e in state.employees)
                    DataRow(
                      onSelectChanged: (_) =>
                          GoRouter.of(context).go('/employees/${e.id}'),
                      cells: [
                        DataCell(
                          _EmployeeNameCell(employee: e),
                        ),
                        DataCell(Text(e.jobTitle)),
                        DataCell(Text(_formatType(e.employmentType))),
                        DataCell(Text(formatDate(e.hireDate))),
                        DataCell(_StatusBadge(status: e.status)),
                      ],
                    ),
                ],
              ),
            ),
            if (state.isLoadingMore)
              const Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else if (!state.hasMore)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  '${state.employees.length} employees total',
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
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

class _EmployeeNameCell extends StatelessWidget {
  const _EmployeeNameCell({required this.employee});

  final Employee employee;

  @override
  Widget build(BuildContext context) {
    final initials =
        '${employee.firstName.isNotEmpty ? employee.firstName[0] : ''}'
        '${employee.lastName.isNotEmpty ? employee.lastName[0] : ''}';

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 16,
          backgroundColor:
              Theme.of(context).colorScheme.primaryContainer,
          backgroundImage:
              employee.photoUrl != null && employee.photoUrl!.isNotEmpty
                  ? CachedNetworkImageProvider(employee.photoUrl!)
                  : null,
          child: (employee.photoUrl == null || employee.photoUrl!.isEmpty)
              ? Text(
                  initials.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
                )
              : null,
        ),
        const SizedBox(width: 10),
        Text(
          employee.fullName,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}

// ── Mobile card list view ────────────────────────────────────────────────────

class _CardListView extends StatelessWidget {
  const _CardListView({required this.state});

  final EmployeesDirectoryState state;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                      : Text(
                          '${state.employees.length} employees',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
            ),
          );
        }
        final e = state.employees[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            onTap: () => GoRouter.of(context).go('/employees/${e.id}'),
            leading: CircleAvatar(
              backgroundColor:
                  Theme.of(context).colorScheme.primaryContainer,
              backgroundImage:
                  e.photoUrl != null && e.photoUrl!.isNotEmpty
                      ? CachedNetworkImageProvider(e.photoUrl!)
                      : null,
              child: (e.photoUrl == null || e.photoUrl!.isEmpty)
                  ? Text(
                      e.firstName.isNotEmpty ? e.firstName[0] : '?',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                      ),
                    )
                  : null,
            ),
            title: Text(
              e.fullName,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text('${e.jobTitle} · ${formatDate(e.hireDate)}'),
            trailing: _StatusBadge(status: e.status),
          ),
        );
      },
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Status badge
// ────────────────────────────────────────────────────────────────────────────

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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
