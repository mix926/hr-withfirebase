import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_shimmer.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/attendance_record.dart';
import 'attendance_providers.dart';

/// Attendance screen: clock in / out with server timestamps and a live
/// team log for today.
class AttendanceScreen extends ConsumerWidget {
  const AttendanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final record = ref.watch(myTodayRecordProvider);
    final clock = ref.watch(attendanceClockControllerProvider);
    final history = ref.watch(myAttendanceProvider);
    final teamLog = ref.watch(todayAttendanceProvider);

    // Surface clock action failures via snackbar.
    ref.listen(attendanceClockControllerProvider, (prev, next) {
      if (next.error != null && next.error != prev?.error) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(next.error!)));
      }
    });

    final clockedIn = record?.isClockedIn ?? false;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(
                  user?.displayName ?? user?.email ?? '',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  record == null
                      ? 'Not clocked in today'
                      : clockedIn
                          ? 'Clocked in at ${formatDateTime(record.clockIn)}'
                          : 'Clocked out at ${formatDateTime(record.clockOut)}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                // The in-flight flag disables the buttons while the
                // server-timestamped write is running, preventing
                // duplicate clocking entries.
                FilledButton.icon(
                  onPressed: clock.isInFlight || clockedIn
                      ? null
                      : () => ref
                          .read(attendanceClockControllerProvider.notifier)
                          .clockIn(),
                  icon: const Icon(Icons.login),
                  label: const Text('Clock in'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: clock.isInFlight || !clockedIn
                      ? null
                      : () => ref
                          .read(attendanceClockControllerProvider.notifier)
                          .clockOut(),
                  icon: const Icon(Icons.logout),
                  label: const Text('Clock out'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text('My recent attendance',
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        history.when(
          loading: () => const LoadingShimmer(itemCount: 3),
          error: (error, _) => ErrorView(
            message: 'Failed to load history.',
            onRetry: () => ref.invalidate(myAttendanceProvider),
          ),
          data: (records) => records.isEmpty
              ? const EmptyStateView(
                  message: 'No attendance records yet.',
                )
              : Column(
                  children: records
                      .map(
                        (r) => ListTile(
                          dense: true,
                          leading: const Icon(Icons.event_available),
                          title: Text(formatDate(r.date)),
                          subtitle: Text(
                            '${r.clockIn == null ? '—' : formatDateTime(r.clockIn)} → '
                            '${r.clockOut == null ? '—' : formatDateTime(r.clockOut)}',
                          ),
                        ),
                      )
                      .toList(),
                ),
        ),
        const SizedBox(height: 16),
        Text('Team today', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        teamLog.when(
          loading: () => const LoadingShimmer(itemCount: 3),
          error: (error, _) => ErrorView(
            message: 'Failed to load today\'s log.',
            onRetry: () => ref.invalidate(todayAttendanceProvider),
          ),
          data: (records) => records.isEmpty
              ? const EmptyStateView(
                  message: 'Nobody has clocked in yet today.',
                )
              : Column(
                  children: records
                      .map((r) => _TeamLogTile(record: r))
                      .toList(),
                ),
        ),
      ],
    );
  }
}

/// A single row in the team log that resolves `employeeId` → `displayName`
/// via [employeeDisplayNameProvider] so the tile shows a real name rather
/// than a raw uid.
class _TeamLogTile extends ConsumerWidget {
  const _TeamLogTile({required this.record});

  final AttendanceRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nameAsync =
        ref.watch(employeeDisplayNameProvider(record.employeeId));

    final displayName = nameAsync.maybeWhen(
      data: (name) => name,
      orElse: () => record.employeeId,
    );

    final initial =
        displayName.isNotEmpty ? displayName[0].toUpperCase() : '?';

    return ListTile(
      dense: true,
      leading: CircleAvatar(child: Text(initial)),
      title: nameAsync.isLoading
          ? const SizedBox(
              height: 12,
              width: 80,
              child: LinearProgressIndicator(),
            )
          : Text(displayName),
      subtitle: Text(
        record.clockOut == null
            ? 'In since ${formatDateTime(record.clockIn)}'
            : 'In ${formatDateTime(record.clockIn)} → out '
                '${formatDateTime(record.clockOut)}',
      ),
    );
  }
}
