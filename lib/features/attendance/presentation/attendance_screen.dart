import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_shimmer.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/attendance_record.dart';
import 'attendance_providers.dart';

class AttendanceScreen extends ConsumerWidget {
  const AttendanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(attendanceClockControllerProvider, (prev, next) {
      if (next.error != null && next.error != prev?.error) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(next.error!)));
      }
    });

    return SingleChildScrollView(
      padding: responsivePadding(context),
      child: ContentConstraint(
        child: context.isDesktop ? const _DesktopLayout() : const _MobileLayout(),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Layouts
// ────────────────────────────────────────────────────────────────────────────

class _DesktopLayout extends StatelessWidget {
  const _DesktopLayout();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ClockCard(),
        SizedBox(height: 28),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: _HistoryCard()),
            SizedBox(width: 24),
            Expanded(flex: 2, child: _TeamCard()),
          ],
        ),
      ],
    );
  }
}

class _MobileLayout extends StatelessWidget {
  const _MobileLayout();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        _ClockCard(),
        SizedBox(height: 20),
        _HistoryCard(),
        SizedBox(height: 20),
        _TeamCard(),
      ],
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Clock in / out card
// ────────────────────────────────────────────────────────────────────────────

class _ClockCard extends ConsumerWidget {
  const _ClockCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user      = ref.watch(currentUserProvider);
    final record    = ref.watch(myTodayRecordProvider);
    final clock     = ref.watch(attendanceClockControllerProvider);
    final isDesktop = context.isDesktop;

    final clockedIn  = record?.isClockedIn ?? false;
    final statusText = record == null
        ? 'Not clocked in today'
        : clockedIn
            ? 'Clocked in at ${formatDateTime(record.clockIn)}'
            : 'Clocked out at ${formatDateTime(record.clockOut)}';

    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton.icon(
          onPressed: clock.isInFlight || clockedIn
              ? null
              : () => ref
                  .read(attendanceClockControllerProvider.notifier)
                  .clockIn(),
          icon: const Icon(Icons.login, size: 18),
          label: const Text('Clock in'),
        ),
        const SizedBox(width: 10),
        OutlinedButton.icon(
          onPressed: clock.isInFlight || !clockedIn
              ? null
              : () => ref
                  .read(attendanceClockControllerProvider.notifier)
                  .clockOut(),
          icon: const Icon(Icons.logout, size: 18),
          label: const Text('Clock out'),
        ),
      ],
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: isDesktop
            ? Row(
                children: [
                  _StatusDot(clockedIn: clockedIn),
                  const SizedBox(width: 20),
                  Expanded(
                    child: _ClockInfo(
                      name: user?.displayName ?? user?.email ?? '',
                      statusText: statusText,
                    ),
                  ),
                  actions,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _StatusDot(clockedIn: clockedIn),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _ClockInfo(
                          name: user?.displayName ?? user?.email ?? '',
                          statusText: statusText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  actions,
                ],
              ),
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.clockedIn});
  final bool clockedIn;

  @override
  Widget build(BuildContext context) {
    final color = clockedIn
        ? const Color(0xFF10B981)
        : Theme.of(context).colorScheme.onSurfaceVariant;

    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(
        clockedIn ? Icons.radio_button_checked : Icons.radio_button_off,
        color: color,
        size: 26,
      ),
    );
  }
}

class _ClockInfo extends StatelessWidget {
  const _ClockInfo({required this.name, required this.statusText});
  final String name;
  final String statusText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          statusText,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// My attendance history
// ────────────────────────────────────────────────────────────────────────────

class _HistoryCard extends ConsumerWidget {
  const _HistoryCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history   = ref.watch(myAttendanceProvider);
    final isDesktop = context.isDesktop;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('My attendance history',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            history.when(
              loading: () => const LoadingShimmer(itemCount: 4),
              error: (e, _) => ErrorView(
                message: 'Failed to load history.',
                onRetry: () => ref.invalidate(myAttendanceProvider),
              ),
              data: (records) {
                if (records.isEmpty) {
                  return const EmptyStateView(
                      message: 'No attendance records yet.');
                }
                return isDesktop
                    ? _HistoryTable(records: records)
                    : _HistoryList(records: records);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryTable extends StatelessWidget {
  const _HistoryTable({required this.records});
  final List<AttendanceRecord> records;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('DATE')),
          DataColumn(label: Text('CLOCK IN')),
          DataColumn(label: Text('CLOCK OUT')),
          DataColumn(label: Text('DURATION')),
          DataColumn(label: Text('STATUS')),
        ],
        rows: records.map((r) {
          final dur = (r.clockIn != null && r.clockOut != null)
              ? _duration(r.clockOut!.difference(r.clockIn!))
              : '—';
          return DataRow(cells: [
            DataCell(Text(formatDate(r.date))),
            DataCell(Text(r.clockIn  != null ? _hm(r.clockIn!)  : '—')),
            DataCell(Text(r.clockOut != null ? _hm(r.clockOut!) : '—')),
            DataCell(Text(dur)),
            DataCell(_AttendanceChip(record: r)),
          ]);
        }).toList(),
      ),
    );
  }

  String _hm(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  String _duration(Duration d) => '${d.inHours}h ${d.inMinutes % 60}m';
}

class _HistoryList extends StatelessWidget {
  const _HistoryList({required this.records});
  final List<AttendanceRecord> records;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: records
          .map((r) => ListTile(
                dense: true,
                leading: const Icon(Icons.event_available),
                title: Text(formatDate(r.date)),
                subtitle: Text(
                  '${r.clockIn  == null ? '—' : formatDateTime(r.clockIn)} → '
                  '${r.clockOut == null ? '—' : formatDateTime(r.clockOut)}',
                ),
                trailing: _AttendanceChip(record: r),
              ))
          .toList(),
    );
  }
}

class _AttendanceChip extends StatelessWidget {
  const _AttendanceChip({required this.record});
  final AttendanceRecord record;

  @override
  Widget build(BuildContext context) {
    final (label, color) = record.isClockedIn
        ? ('In',     const Color(0xFF10B981))
        : record.clockOut != null
            ? ('Done',   const Color(0xFF3B82F6))
            : ('Absent', const Color(0xFF6B7280));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label,
          style: TextStyle(
              color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Team log for today
// ────────────────────────────────────────────────────────────────────────────

class _TeamCard extends ConsumerWidget {
  const _TeamCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teamLog   = ref.watch(todayAttendanceProvider);
    final isDesktop = context.isDesktop;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Team today',
                    style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                teamLog.whenOrNull(
                      data: (r) => Text('${r.length} present',
                          style: Theme.of(context).textTheme.labelMedium),
                    ) ??
                    const SizedBox.shrink(),
              ],
            ),
            const SizedBox(height: 16),
            teamLog.when(
              loading: () => const LoadingShimmer(itemCount: 3),
              error: (e, _) => ErrorView(
                message: 'Failed to load team log.',
                onRetry: () => ref.invalidate(todayAttendanceProvider),
              ),
              data: (records) {
                if (records.isEmpty) {
                  return const EmptyStateView(
                      message: 'Nobody has clocked in yet today.');
                }
                return isDesktop
                    ? _TeamGrid(records: records)
                    : _TeamList(records: records);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TeamGrid extends ConsumerWidget {
  const _TeamGrid({required this.records});
  final List<AttendanceRecord> records;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: records.map((r) {
        final nameAsync =
            ref.watch(employeeDisplayNameProvider(r.employeeId));
        final name =
            nameAsync.maybeWhen(data: (n) => n, orElse: () => r.employeeId);
        final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
        final colorScheme = Theme.of(context).colorScheme;

        return Tooltip(
          message: r.clockOut == null
              ? 'In since ${formatDateTime(r.clockIn)}'
              : 'Out at ${formatDateTime(r.clockOut)}',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: r.isClockedIn
                    ? const Color(0xFF10B981).withValues(alpha: 0.15)
                    : colorScheme.surfaceContainerHighest,
                child: Text(
                  initial,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: r.isClockedIn
                        ? const Color(0xFF10B981)
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: 60,
                child: Text(
                  name.split(' ').first,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _TeamList extends ConsumerWidget {
  const _TeamList({required this.records});
  final List<AttendanceRecord> records;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: records.map((r) => _TeamLogTile(record: r)).toList(),
    );
  }
}

class _TeamLogTile extends ConsumerWidget {
  const _TeamLogTile({required this.record});
  final AttendanceRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nameAsync =
        ref.watch(employeeDisplayNameProvider(record.employeeId));
    final name =
        nameAsync.maybeWhen(data: (n) => n, orElse: () => record.employeeId);
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';

    return ListTile(
      dense: true,
      leading: CircleAvatar(child: Text(initial)),
      title: nameAsync.isLoading
          ? const SizedBox(
              height: 12, width: 80, child: LinearProgressIndicator())
          : Text(name),
      subtitle: Text(
        record.clockOut == null
            ? 'In since ${formatDateTime(record.clockIn)}'
            : 'In ${formatDateTime(record.clockIn)} → out '
                '${formatDateTime(record.clockOut)}',
      ),
    );
  }
}
