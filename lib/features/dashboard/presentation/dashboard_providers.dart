import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase_providers.dart';
import '../../../core/utils/logger.dart';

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

  final int headCount;
  final int activeCount;
  final int onLeaveCount;
  final int pendingLeaveCount;
  final int attendanceToday;
  final double turnoverRate;

  /// Zeroed-out fallback returned when Firestore is unreachable.
  static const empty = DashboardStats(
    headCount: 0,
    activeCount: 0,
    onLeaveCount: 0,
    pendingLeaveCount: 0,
    attendanceToday: 0,
    turnoverRate: 0,
  );
}

// ── dashboardStatsProvider ────────────────────────────────────────────────────
//
// FIX: the original Future.wait([...]) meant one failing query took down the
// entire dashboard.  Each query now has its own try/catch; failures default
// to 0 and are logged.  The dashboard shows useful partial data even when a
// single query fails (e.g. missing index, permission error, offline).
final dashboardStatsProvider = FutureProvider<DashboardStats>((ref) async {
  final db         = ref.watch(firestoreProvider);
  final today      = DateTime.now();
  final startOfDay = DateTime(today.year, today.month, today.day);

  int activeCount       = 0;
  int onLeaveCount      = 0;
  int pendingLeaveCount = 0;
  int attendanceToday   = 0;

  try {
    final snap = await db
        .collection('employees')
        .where('status', isEqualTo: 'active')
        .count()
        .get();
    activeCount = snap.count ?? 0;
  } catch (e) {
    log('dashboardStats: active count failed',
        level: LogLevel.warning, context: {'error': e.toString()});
  }

  try {
    final snap = await db
        .collection('employees')
        .where('status', isEqualTo: 'onLeave')
        .count()
        .get();
    onLeaveCount = snap.count ?? 0;
  } catch (e) {
    log('dashboardStats: onLeave count failed',
        level: LogLevel.warning, context: {'error': e.toString()});
  }

  try {
    final snap = await db
        .collection('leave_requests')
        .where('status', isEqualTo: 'pending')
        .count()
        .get();
    pendingLeaveCount = snap.count ?? 0;
  } catch (e) {
    log('dashboardStats: pending leave count failed',
        level: LogLevel.warning, context: {'error': e.toString()});
  }

  try {
    final snap = await db
        .collection('attendance_logs')
        .where('date',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .count()
        .get();
    attendanceToday = snap.count ?? 0;
  } catch (e) {
    log('dashboardStats: attendance today count failed',
        level: LogLevel.warning, context: {'error': e.toString()});
  }

  final totalHead    = activeCount + onLeaveCount;
  final turnoverRate =
      totalHead == 0 ? 0.0 : (onLeaveCount / totalHead).clamp(0.0, 1.0);

  return DashboardStats(
    headCount:         totalHead,
    activeCount:       activeCount,
    onLeaveCount:      onLeaveCount,
    pendingLeaveCount: pendingLeaveCount,
    attendanceToday:   attendanceToday,
    turnoverRate:      turnoverRate,
  );
});

// ── monthlyHeadcountProvider ──────────────────────────────────────────────────
//
// FIX: wrapped per-month in try/catch so a missing Firestore index on
// hireDate returns an empty bar rather than crashing the chart.
final monthlyHeadcountProvider =
    FutureProvider<List<({int month, int count})>>((ref) async {
  final db  = ref.watch(firestoreProvider);
  final now = DateTime.now();

  final months = List.generate(6, (i) {
    final offset = 5 - i;
    final year   = (now.month - offset) <= 0 ? now.year - 1 : now.year;
    final month  = ((now.month - offset - 1) % 12) + 1;
    return DateTime(year, month);
  });

  final results = <({int month, int count})>[];

  for (final start in months) {
    final end = DateTime(
      start.month == 12 ? start.year + 1 : start.year,
      start.month == 12 ? 1 : start.month + 1,
    );

    int count = 0;
    try {
      final snap = await db
          .collection('employees')
          .where('hireDate',
              isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('hireDate', isLessThan: Timestamp.fromDate(end))
          .count()
          .get();
      count = snap.count ?? 0;
    } catch (e) {
      log('monthlyHeadcount: query failed for month ${start.month}',
          level: LogLevel.warning, context: {'error': e.toString()});
    }

    results.add((month: start.month, count: count));
  }

  return results;
});
