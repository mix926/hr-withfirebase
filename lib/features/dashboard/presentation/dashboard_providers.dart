import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase_providers.dart';

/// Aggregate statistics shown on the HR dashboard.
class DashboardStats {
  const DashboardStats({
    required this.headCount,
    required this.activeCount,
    required this.onLeaveCount,
    required this.pendingLeaveCount,
    required this.attendanceToday,
    required this.turnoverRate,
  });

  /// Total active employees (status == active).
  final int headCount;

  /// Alias for headCount, kept for semantic clarity.
  final int activeCount;

  /// Employees currently on leave.
  final int onLeaveCount;

  /// Leave requests awaiting review.
  final int pendingLeaveCount;

  /// Clock-in events recorded today.
  final int attendanceToday;

  /// Rough turnover indicator (onLeave / headCount), clamped to [0, 1].
  final double turnoverRate;
}

/// Runs four Firestore count queries in parallel and assembles
/// [DashboardStats].
final dashboardStatsProvider = FutureProvider<DashboardStats>((ref) async {
  final db = ref.watch(firestoreProvider);

  final today = DateTime.now();
  final startOfDay = DateTime(today.year, today.month, today.day);

  final results = await Future.wait([
    db
        .collection('employees')
        .where('status', isEqualTo: 'active')
        .count()
        .get(),
    db
        .collection('employees')
        .where('status', isEqualTo: 'onLeave')
        .count()
        .get(),
    db
        .collection('leave_requests')
        .where('status', isEqualTo: 'pending')
        .count()
        .get(),
    db
        .collection('attendance_logs')
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .count()
        .get(),
  ]);

  final activeCount = results[0].count ?? 0;
  final onLeaveCount = results[1].count ?? 0;
  final pendingLeaveCount = results[2].count ?? 0;
  final attendanceToday = results[3].count ?? 0;

  final totalHead = activeCount + onLeaveCount;
  final turnoverRate =
      totalHead == 0 ? 0.0 : (onLeaveCount / totalHead).clamp(0.0, 1.0);

  return DashboardStats(
    headCount: totalHead,
    activeCount: activeCount,
    onLeaveCount: onLeaveCount,
    pendingLeaveCount: pendingLeaveCount,
    attendanceToday: attendanceToday,
    turnoverRate: turnoverRate,
  );
});

/// Monthly headcount snapshot for the last 6 months (bar chart data).
///
/// Each record counts employees whose `hireDate` falls within that
/// calendar month as a rough historical headcount proxy. For a
/// production system this would read a dedicated headcount_snapshots
/// collection, but this query works without extra infrastructure.
final monthlyHeadcountProvider =
    FutureProvider<List<({int month, int count})>>((ref) async {
  final db = ref.watch(firestoreProvider);
  final now = DateTime.now();

  // Build 6-month window, oldest first.
  final months = List.generate(6, (i) {
    final offset = 5 - i;
    final year = now.month - offset <= 0
        ? now.year - 1
        : now.year;
    final month = ((now.month - offset - 1) % 12) + 1;
    return DateTime(year, month);
  });

  final counts = await Future.wait(
    months.map((start) {
      final end = DateTime(
        start.month == 12 ? start.year + 1 : start.year,
        start.month == 12 ? 1 : start.month + 1,
      );
      return db
          .collection('employees')
          .where('hireDate',
              isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('hireDate', isLessThan: Timestamp.fromDate(end))
          .count()
          .get();
    }),
  );

  return [
    for (var i = 0; i < months.length; i++)
      (month: months[i].month, count: counts[i].count ?? 0),
  ];
});
