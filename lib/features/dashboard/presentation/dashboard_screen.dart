import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/firebase_providers.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_shimmer.dart';
import '../../auth/domain/user_permissions.dart';
import '../../auth/presentation/auth_providers.dart';
import 'dashboard_providers.dart';

/// Top-level HR dashboard — visible to HR admins only.
///
/// Shows stat cards, a 6-month headcount bar chart, an employment-type
/// pie chart, and the five most recent leave requests.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);

    if (user == null || !user.canViewFullDirectory) {
      return const EmptyStateView(
        message: 'You do not have permission to view the dashboard.',
      );
    }

    return const _DashboardBody();
  }
}

class _DashboardBody extends ConsumerWidget {
  const _DashboardBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(dashboardStatsProvider);
    final headcountAsync = ref.watch(monthlyHeadcountProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(dashboardStatsProvider)
          ..invalidate(monthlyHeadcountProvider);
        await Future.wait([
          ref.read(dashboardStatsProvider.future),
          ref.read(monthlyHeadcountProvider.future),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Stat cards ──────────────────────────────────────────────
          statsAsync.when(
            loading: () => const LoadingShimmer(itemCount: 1),
            error: (error, _) => ErrorView(
              message: error is Failure ? error.message : 'Failed to load stats.',
              onRetry: () => ref.invalidate(dashboardStatsProvider),
            ),
            data: (stats) => _StatCardsRow(stats: stats),
          ),
          const SizedBox(height: 20),

          // ── Bar chart ───────────────────────────────────────────────
          Text(
            'Headcount trend (last 6 months)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          headcountAsync.when(
            loading: () => const SizedBox(
              height: 180,
              child: LoadingShimmer(itemCount: 1),
            ),
            error: (error, _) => ErrorView(
              message: error is Failure
                  ? error.message
                  : 'Failed to load headcount data.',
              onRetry: () => ref.invalidate(monthlyHeadcountProvider),
            ),
            data: (months) => _HeadcountBarChart(months: months),
          ),
          const SizedBox(height: 20),

          // ── Pie chart ───────────────────────────────────────────────
          Text(
            'Employment type breakdown',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          const _EmploymentTypePieChart(),
          const SizedBox(height: 20),

          // ── Recent activity ─────────────────────────────────────────
          Text(
            'Recent leave requests',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          const _RecentLeaveActivity(),
        ],
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Stat cards
// ────────────────────────────────────────────────────────────────────────────

class _StatCardsRow extends StatelessWidget {
  const _StatCardsRow({required this.stats});

  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.6,
      children: [
        _StatCard(
          icon: Icons.people,
          value: '${stats.headCount}',
          label: 'Total Employees',
          color: Colors.blue,
        ),
        _StatCard(
          icon: Icons.beach_access,
          value: '${stats.onLeaveCount}',
          label: 'On Leave',
          color: Colors.orange,
        ),
        _StatCard(
          icon: Icons.pending_actions,
          value: '${stats.pendingLeaveCount}',
          label: 'Pending Leave',
          color: Colors.amber,
        ),
        _StatCard(
          icon: Icons.how_to_reg,
          value: '${stats.attendanceToday}',
          label: 'Present Today',
          color: Colors.green,
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.15),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Bar chart
// ────────────────────────────────────────────────────────────────────────────

class _HeadcountBarChart extends StatelessWidget {
  const _HeadcountBarChart({required this.months});

  final List<({int month, int count})> months;

  static const _monthNames = [
    '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final maxY = months.isEmpty
        ? 10.0
        : (months.map((m) => m.count).reduce((a, b) => a > b ? a : b) + 2)
            .toDouble();

    final groups = [
      for (var i = 0; i < months.length; i++)
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: months[i].count.toDouble(),
              color: Theme.of(context).colorScheme.primary,
              width: 18,
              borderRadius: BorderRadius.circular(4),
            ),
          ],
        ),
    ];

    return SizedBox(
      height: 200,
      child: BarChart(
        BarChartData(
          maxY: maxY,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= months.length) {
                    return const SizedBox.shrink();
                  }
                  return Text(
                    _monthNames[months[idx].month],
                    style: const TextStyle(fontSize: 11),
                  );
                },
              ),
            ),
          ),
          barGroups: groups,
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Pie chart — employment type breakdown
// ────────────────────────────────────────────────────────────────────────────

final _employmentTypeBreakdownProvider =
    FutureProvider<Map<String, int>>((ref) async {
  final db = ref.watch(firestoreProvider);
  final types = ['fullTime', 'partTime', 'contract', 'probation'];

  final counts = await Future.wait(
    types.map(
      (t) => db
          .collection('employees')
          .where('employmentType', isEqualTo: t)
          .count()
          .get(),
    ),
  );

  return {
    for (var i = 0; i < types.length; i++)
      types[i]: counts[i].count ?? 0,
  };
});

class _EmploymentTypePieChart extends ConsumerWidget {
  const _EmploymentTypePieChart();

  static const _colors = [
    Colors.blue,
    Colors.green,
    Colors.orange,
    Colors.purple,
  ];

  static const _labels = {
    'fullTime': 'Full-time',
    'partTime': 'Part-time',
    'contract': 'Contract',
    'probation': 'Probation',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final breakdownAsync = ref.watch(_employmentTypeBreakdownProvider);

    return breakdownAsync.when(
      loading: () => const SizedBox(
        height: 180,
        child: LoadingShimmer(itemCount: 1),
      ),
      error: (error, _) => ErrorView(
        message: error is Failure
            ? error.message
            : 'Failed to load employment data.',
        onRetry: () => ref.invalidate(_employmentTypeBreakdownProvider),
      ),
      data: (breakdown) {
        final total =
            breakdown.values.fold(0, (sum, v) => sum + v);

        if (total == 0) {
          return const EmptyStateView(message: 'No employee data yet.');
        }

        final keys = breakdown.keys.toList();
        final sections = [
          for (var i = 0; i < keys.length; i++)
            if (breakdown[keys[i]]! > 0)
              PieChartSectionData(
                value: breakdown[keys[i]]!.toDouble(),
                color: _colors[i % _colors.length],
                title:
                    '${((breakdown[keys[i]]! / total) * 100).toStringAsFixed(0)}%',
                titleStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                radius: 70,
              ),
        ];

        return Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 180,
                child: PieChart(
                  PieChartData(
                    sections: sections,
                    sectionsSpace: 2,
                    centerSpaceRadius: 30,
                  ),
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < keys.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: _colors[i % _colors.length],
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${_labels[keys[i]] ?? keys[i]} '
                          '(${breakdown[keys[i]]})',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Recent leave activity
// ────────────────────────────────────────────────────────────────────────────

final _recentLeaveProvider = StreamProvider<List<Map<String, dynamic>>>(
  (ref) {
    return ref
        .watch(firestoreProvider)
        .collection('leave_requests')
        .orderBy('requestedAt', descending: true)
        .limit(5)
        .snapshots()
        .map(
          (snap) => snap.docs.map((d) => {'id': d.id, ...d.data()}).toList(),
        );
  },
);

class _RecentLeaveActivity extends ConsumerWidget {
  const _RecentLeaveActivity();

  static const _statusColors = {
    'pending': Colors.orange,
    'approved': Colors.green,
    'rejected': Colors.red,
    'cancelled': Colors.grey,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leaveAsync = ref.watch(_recentLeaveProvider);

    return leaveAsync.when(
      loading: () => const LoadingShimmer(itemCount: 3),
      error: (error, _) => ErrorView(
        message: error is Failure
            ? error.message
            : 'Failed to load recent activity.',
        onRetry: () => ref.invalidate(_recentLeaveProvider),
      ),
      data: (requests) {
        if (requests.isEmpty) {
          return const EmptyStateView(message: 'No leave requests yet.');
        }
        return Column(
          children: [
            for (final r in requests)
              Card(
                child: ListTile(
                  leading: Icon(
                    Icons.beach_access,
                    color: _statusColors[r['status'] as String? ?? ''] ??
                        Colors.grey,
                  ),
                  title: Text(
                    (r['employeeName'] as String?) ?? 'Unknown',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  subtitle: Text(
                    '${r['type'] ?? ''} · ${r['status'] ?? ''}',
                  ),
                  trailing: Chip(
                    label: Text(r['status'] as String? ?? ''),
                    visualDensity: VisualDensity.compact,
                    backgroundColor: (_statusColors[
                                r['status'] as String? ?? ''] ??
                            Colors.grey)
                        .withValues(alpha: 0.15),
                    side: BorderSide.none,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
