import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_shimmer.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../../auth/domain/user_permissions.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/shift.dart';
import 'shifts_providers.dart';

/// Top-level shift management screen.
///
/// - HR admin / manager: horizontal weekly grid (Mon–Sun × shift rows)
///   where tapping a cell opens an assignment dialog.
/// - Employee: a plain list of their own upcoming / recent shifts.
class ShiftsScreen extends ConsumerWidget {
  const ShiftsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final canManage = user?.canEditEmployeeProfiles == true ||
        user?.canApproveLeave == true; // hr_admin or manager

    if (!canManage) {
      return const _EmployeeShiftsView();
    }

    return const _AdminWeeklyGrid();
  }
}

// ── Employee view ─────────────────────────────────────────────────────────

class _EmployeeShiftsView extends ConsumerWidget {
  const _EmployeeShiftsView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myShifts = ref.watch(myShiftsProvider);

    return myShifts.when(
      loading: () => const LoadingShimmer(itemCount: 5),
      error: (error, _) => ErrorView(
        message: 'Failed to load your shifts.',
        onRetry: () => ref.invalidate(myShiftsProvider),
      ),
      data: (assignments) {
        if (assignments.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text('No shifts assigned yet.'),
            ),
          );
        }
        return ListView.separated(
          padding: responsivePadding(context),
          itemCount: assignments.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final a = assignments[index];
            return ContentConstraint(
              maxWidth: 720,
              child: _ShiftAssignmentCard(assignment: a),
            );
          },
        );
      },
    );
  }
}

class _ShiftAssignmentCard extends StatelessWidget {
  const _ShiftAssignmentCard({required this.assignment});

  final ShiftAssignment assignment;

  @override
  Widget build(BuildContext context) {
    final dateLabel = DateFormat.yMMMEd().format(assignment.date);
    return Card(
      child: ListTile(
        leading: const Icon(Icons.schedule),
        title: Text(assignment.shiftName),
        subtitle: Text(dateLabel),
        trailing: assignment.note != null
            ? Tooltip(
                message: assignment.note!,
                child: const Icon(Icons.info_outline, size: 18),
              )
            : null,
      ),
    );
  }
}

// ── Admin weekly grid ─────────────────────────────────────────────────────

class _AdminWeeklyGrid extends ConsumerWidget {
  const _AdminWeeklyGrid();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weekStart = ref.watch(selectedWeekProvider);
    final assignmentsAsync = ref.watch(weekAssignmentsProvider);
    final shiftsAsync = ref.watch(shiftsStreamProvider);

    // Surface mutation errors via snackbar.
    ref.listen(shiftControllerProvider, (prev, next) {
      if (next is AsyncError) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(next.error.toString())),
          );
      }
    });

    return Column(
      children: [
        _WeekNavigationBar(weekStart: weekStart),
        Expanded(
          child: assignmentsAsync.when(
            loading: () => const LoadingShimmer(itemCount: 4),
            error: (error, _) => ErrorView(
              message: 'Failed to load schedule.',
              onRetry: () {
                ref.invalidate(weekAssignmentsProvider);
                ref.invalidate(shiftsStreamProvider);
              },
            ),
            data: (assignments) => shiftsAsync.when(
              loading: () => const LoadingShimmer(itemCount: 4),
              error: (error, _) => ErrorView(
                message: 'Failed to load shift definitions.',
                onRetry: () => ref.invalidate(shiftsStreamProvider),
              ),
              data: (shifts) => shifts.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Text('No shift definitions yet.'),
                      ),
                    )
                  : _WeekGrid(
                      weekStart: weekStart,
                      shifts: shifts,
                      assignments: assignments,
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Week navigation bar ───────────────────────────────────────────────────

class _WeekNavigationBar extends ConsumerWidget {
  const _WeekNavigationBar({required this.weekStart});

  final DateTime weekStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weekEnd = weekStart.add(const Duration(days: 6));
    final label =
        '${DateFormat.MMMd().format(weekStart)} – ${DateFormat.MMMd().format(weekEnd)}';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            tooltip: 'Previous week',
            icon: const Icon(Icons.chevron_left),
            onPressed: () =>
                ref.read(selectedWeekProvider.notifier).previousWeek(),
          ),
          GestureDetector(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: weekStart,
                firstDate: DateTime(2020),
                lastDate: DateTime(2030),
              );
              if (picked != null) {
                ref.read(selectedWeekProvider.notifier).goToWeek(picked);
              }
            },
            child: Text(
              label,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            tooltip: 'Next week',
            icon: const Icon(Icons.chevron_right),
            onPressed: () =>
                ref.read(selectedWeekProvider.notifier).nextWeek(),
          ),
        ],
      ),
    );
  }
}

// ── Weekly grid ───────────────────────────────────────────────────────────

class _WeekGrid extends StatelessWidget {
  const _WeekGrid({
    required this.weekStart,
    required this.shifts,
    required this.assignments,
  });

  final DateTime weekStart;
  final List<Shift> shifts;
  final List<ShiftAssignment> assignments;

  static const _dayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SingleChildScrollView(
        child: Table(
          defaultColumnWidth: const FixedColumnWidth(120),
          border: TableBorder.all(
            color: Theme.of(context).dividerColor,
            width: 0.5,
          ),
          children: [
            // Header row: shift label + 7 day columns.
            TableRow(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
              children: [
                _headerCell(context, 'Shift'),
                for (int i = 0; i < 7; i++) ...[
                  _headerCell(
                    context,
                    '${_dayLabels[i]}\n${DateFormat.Md().format(weekStart.add(Duration(days: i)))}',
                  ),
                ],
              ],
            ),
            // One row per shift definition.
            for (final shift in shifts)
              TableRow(
                children: [
                  _shiftLabelCell(context, shift),
                  for (int dayOffset = 0; dayOffset < 7; dayOffset++) ...[
                    _DayCell(
                      shift: shift,
                      date: weekStart.add(Duration(days: dayOffset)),
                      assignments: assignments
                          .where((a) =>
                              a.shiftId == shift.id &&
                              _sameDay(
                                a.date,
                                weekStart.add(Duration(days: dayOffset)),
                              ))
                          .toList(),
                    ),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Widget _headerCell(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context)
            .textTheme
            .labelMedium
            ?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _shiftLabelCell(BuildContext context, Shift shift) {
    final startLabel = Shift.timeToString(shift.startTime);
    final endLabel = Shift.timeToString(shift.endTime);
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(shift.name,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  )),
          Text(
            '$startLabel–$endLabel',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

// ── Individual day cell ───────────────────────────────────────────────────

class _DayCell extends ConsumerWidget {
  const _DayCell({
    required this.shift,
    required this.date,
    required this.assignments,
  });

  final Shift shift;
  final DateTime date;
  final List<ShiftAssignment> assignments;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return InkWell(
      onTap: () => _showAssignDialog(context, ref),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: assignments.isEmpty
            ? const SizedBox(height: 40)
            : Wrap(
                spacing: 4,
                runSpacing: 4,
                children: assignments
                    .map((a) => _AssignmentChip(assignment: a))
                    .toList(),
              ),
      ),
    );
  }

  Future<void> _showAssignDialog(BuildContext context, WidgetRef ref) {
    return showDialog<void>(
      context: context,
      builder: (_) => _AssignShiftDialog(
        shift: shift,
        date: date,
      ),
    );
  }
}

// ── Assignment chip ───────────────────────────────────────────────────────

class _AssignmentChip extends ConsumerWidget {
  const _AssignmentChip({required this.assignment});

  final ShiftAssignment assignment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Chip(
      visualDensity: VisualDensity.compact,
      label: Text(
        assignment.employeeName,
        style: const TextStyle(fontSize: 11),
      ),
      onDeleted: () => ref
          .read(shiftControllerProvider.notifier)
          .deleteAssignment(assignment.id),
      deleteIcon: const Icon(Icons.close, size: 14),
    );
  }
}

// ── Assign shift dialog ───────────────────────────────────────────────────

class _AssignShiftDialog extends ConsumerStatefulWidget {
  const _AssignShiftDialog({
    required this.shift,
    required this.date,
  });

  final Shift shift;
  final DateTime date;

  @override
  ConsumerState<_AssignShiftDialog> createState() => _AssignShiftDialogState();
}

class _AssignShiftDialogState extends ConsumerState<_AssignShiftDialog> {
  String? _selectedEmployeeId;
  String? _selectedEmployeeName;
  String? _selectedShiftId;
  String? _selectedShiftName;
  final _noteController = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    // Pre-select the tapped shift definition.
    _selectedShiftId = widget.shift.id;
    _selectedShiftName = widget.shift.name;
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shiftsAsync = ref.watch(shiftsStreamProvider);
    final dateLabel = DateFormat.yMMMEd().format(widget.date);

    return AlertDialog(
      title: Text('Assign shift — $dateLabel'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Shift dropdown.
            shiftsAsync.when(
              loading: () => const CircularProgressIndicator(),
              error: (_, _) =>
                  const Text('Could not load shifts.'),
              data: (shifts) => DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: 'Shift'),
                initialValue: _selectedShiftId,
                items: shifts
                    .map((s) => DropdownMenuItem(
                          value: s.id,
                          child: Text(s.name),
                          onTap: () {
                            _selectedShiftName = s.name;
                          },
                        ))
                    .toList(),
                onChanged: (value) {
                  if (value == null) return;
                  final shift =
                      shifts.firstWhere((s) => s.id == value);
                  setState(() {
                    _selectedShiftId = value;
                    _selectedShiftName = shift.name;
                  });
                },
              ),
            ),
            const SizedBox(height: 12),
            // Employee id field (free text; a real app would use
            // a searchable employee dropdown backed by the directory).
            TextFormField(
              decoration: const InputDecoration(
                labelText: 'Employee ID',
                hintText: 'e.g. abc123',
              ),
              onChanged: (v) => setState(() => _selectedEmployeeId = v.trim()),
            ),
            const SizedBox(height: 12),
            TextFormField(
              decoration: const InputDecoration(
                labelText: 'Employee name',
              ),
              onChanged: (v) =>
                  setState(() => _selectedEmployeeName = v.trim()),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
              ),
              maxLines: 2,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: const Text('Assign'),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    final employeeId = _selectedEmployeeId;
    final employeeName = _selectedEmployeeName;
    final shiftId = _selectedShiftId;
    final shiftName = _selectedShiftName;

    if (employeeId == null || employeeId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter an employee ID.')),
      );
      return;
    }
    if (employeeName == null || employeeName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter an employee name.')),
      );
      return;
    }
    if (shiftId == null || shiftName == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a shift.')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await ref.read(shiftControllerProvider.notifier).assignShift(
            employeeId: employeeId,
            employeeName: employeeName,
            shiftId: shiftId,
            shiftName: shiftName,
            date: widget.date,
            note: _noteController.text.trim().isEmpty
                ? null
                : _noteController.text.trim(),
          );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      // Error is surfaced by the ref.listen on shiftControllerProvider
      // in _AdminWeeklyGrid; just re-enable the button here.
      if (mounted) setState(() => _submitting = false);
    }
  }
}
