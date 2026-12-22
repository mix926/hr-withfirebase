import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/firebase_providers.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_shimmer.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../../auth/domain/user_permissions.dart';
import '../../auth/presentation/auth_providers.dart';
import 'dashboard_providers.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null || !user.canViewFullDirectory) {
      return const EmptyStateView(
        title: 'You do not have permission to view the dashboard.',
      );
    }
    return const _DashboardBody();
  }
}

class _DashboardBody extends ConsumerWidget {
  const _DashboardBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync     = ref.watch(dashboardStatsProvider);
    final headcountAsync = ref.watch(monthlyHeadcountProvider);
    final isDesktop      = context.isDesktop;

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
      child: SingleChildScrollView(
        padding: responsivePadding(context),
        child: ContentConstraint(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Page header ─────────────────────────────────────────
              _PageHeader(),
              const SizedBox(height: 24),

              // ── Stat cards ──────────────────────────────────────────
              statsAsync.when(
                loading: () => _StatsShimmer(isDesktop: isDesktop),
                error: (e, _) => ErrorView(
                  message: e is Failure ? e.message : 'Failed to load stats.',
                  onRetry: () => ref.invalidate(dashboardStatsProvider),
                ),
                data: (stats) => _StatsGrid(stats: stats),
              ),
              const SizedBox(height: 28),

              // ── Charts row ──────────────────────────────────────────
              isDesktop
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: _HeadcountCard(async: headcountAsync, ref: ref),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          flex: 2,
                          child: const _PieCard(),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        _HeadcountCard(async: headcountAsync, ref: ref),
                        const SizedBox(height: 20),
                        const _PieCard(),
                      ],
                    ),
              const SizedBox(height: 28),

              // ── Recent leave ────────────────────────────────────────
              _SectionLabel('Recent leave requests'),
              const SizedBox(height: 12),
              const _RecentLeaveTable(),
            ],
          ),
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Page header
// ────────────────────────────────────────────────────────────────────────────

class _PageHeader extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final now  = DateTime.now();
    final hour = now.hour;
    final greeting = hour < 12 ? 'Good morning' : hour < 17 ? 'Good afternoon' : 'Good evening';
    final name = user?.displayName ?? user?.email ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$greeting${name.isNotEmpty ? ', ${name.split(' ').first}' : ''}',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 4),
        Text(
          'Here\'s what\'s happening with your team today.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Stat cards grid
// ────────────────────────────────────────────────────────────────────────────

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats});
  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    final cards = [
      _StatData(
        icon: Icons.people_rounded,
        value: '${stats.headCount}',
        label: 'Total Employees',
        sub: '${stats.activeCount} active',
        color: const Color(0xFF3B82F6),
      ),
      _StatData(
        icon: Icons.how_to_reg_rounded,
        value: '${stats.attendanceToday}',
        label: 'Present Today',
        sub: 'clocked in',
        color: const Color(0xFF10B981),
      ),
      _StatData(
        icon: Icons.beach_access_rounded,
        value: '${stats.onLeaveCount}',
        label: 'On Leave',
        sub: 'right now',
        color: const Color(0xFFF59E0B),
      ),
      _StatData(
        icon: Icons.pending_actions_rounded,
        value: '${stats.pendingLeaveCount}',
        label: 'Pending Requests',
        sub: 'awaiting review',
        color: const Color(0xFFEF4444),
      ),
    ];

    return LayoutBuilder(builder: (context, constraints) {
      final cols = constraints.maxWidth >= 900
          ? 4
          : constraints.maxWidth >= 600
              ? 2
              : 2;

      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 1.5,
        ),
        itemCount: cards.length,
        itemBuilder: (context, i) => _StatCard(data: cards[i]),
      );
    });
  }
}

class _StatData {
  const _StatData({
    required this.icon,
    required this.value,
    required this.label,
    required this.sub,
    required this.color,
  });
  final IconData icon;
  final String value;
  final String label;
  final String sub;
  final Color color;
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.data});
  final _StatData data;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxHeight < 130;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: data.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(data.icon, color: data.color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        data.value,
                        style: (compact
                                ? Theme.of(context).textTheme.headlineMedium
                                : Theme.of(context).textTheme.displaySmall)
                            ?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        data.label,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: colorScheme.onSurface,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        data.sub,
                        style: Theme.of(context).textTheme.labelSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatsShimmer extends StatelessWidget {
  const _StatsShimmer({required this.isDesktop});
  final bool isDesktop;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: isDesktop ? 4 : 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 1.5,
      ),
      itemCount: 4,
      itemBuilder: (context, i) => const LoadingShimmer(itemCount: 1),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Headcount bar chart card
// ────────────────────────────────────────────────────────────────────────────

class _HeadcountCard extends StatelessWidget {
  const _HeadcountCard({required this.async, required this.ref});
  final AsyncValue<List<({int month, int count})>> async;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionLabel('Headcount trend (last 6 months)'),
            const SizedBox(height: 16),
            async.when(
              loading: () => const SizedBox(
                height: 200,
                child: LoadingShimmer(itemCount: 1),
              ),
              error: (e, _) => ErrorView(
                message: 'Failed to load headcount.',
                onRetry: () => ref.invalidate(monthlyHeadcountProvider),
              ),
              data: (months) => _BarChart(months: months),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarChart extends StatelessWidget {
  const _BarChart({required this.months});
  final List<({int month, int count})> months;

  static const _monthNames = [
    '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final maxY = months.isEmpty
        ? 10.0
        : (months.map((m) => m.count).reduce((a, b) => a > b ? a : b) + 2)
            .toDouble();

    final groups = [
      for (var i = 0; i < months.length; i++)
        BarChartGroupData(x: i, barRods: [
          BarChartRodData(
            toY: months[i].count.toDouble(),
            color: colorScheme.primary,
            width: 24,
            borderRadius: BorderRadius.circular(6),
            backDrawRodData: BackgroundBarChartRodData(
              show: true,
              toY: maxY,
              color: colorScheme.surfaceContainerHighest,
            ),
          ),
        ]),
    ];

    return SizedBox(
      height: 200,
      child: BarChart(BarChartData(
        maxY: maxY,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final idx = value.toInt();
                if (idx < 0 || idx >= months.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _monthNames[months[idx].month],
                    style: TextStyle(
                      fontSize: 11,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: groups,
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => colorScheme.inverseSurface,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              return BarTooltipItem(
                '${rod.toY.toInt()}',
                TextStyle(
                  color: colorScheme.onInverseSurface,
                  fontWeight: FontWeight.bold,
                ),
              );
            },
          ),
        ),
      )),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Employment type pie chart card
// ────────────────────────────────────────────────────────────────────────────

final _employmentTypeBreakdownProvider =
    FutureProvider<Map<String, int>>((ref) async {
  final db    = ref.watch(firestoreProvider);
  final types = ['fullTime', 'partTime', 'contract', 'probation'];
  final counts = await Future.wait(
    types.map((t) => db
        .collection('employees')
        .where('employmentType', isEqualTo: t)
        .count()
        .get()),
  );
  return { for (var i = 0; i < types.length; i++) types[i]: counts[i].count ?? 0 };
});

class _PieCard extends ConsumerWidget {
  const _PieCard();

  static const _colors = [
    Color(0xFF3B82F6),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFF8B5CF6),
  ];
  static const _labels = {
    'fullTime':  'Full-time',
    'partTime':  'Part-time',
    'contract':  'Contract',
    'probation': 'Probation',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final breakdownAsync = ref.watch(_employmentTypeBreakdownProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionLabel('Employment breakdown'),
            const SizedBox(height: 16),
            breakdownAsync.when(
              loading: () => const SizedBox(
                height: 200,
                child: LoadingShimmer(itemCount: 1),
              ),
              error: (e, _) => const ErrorView(message: 'Failed to load.'),
              data: (data) {
                final total = data.values.fold(0, (s, v) => s + v);
                if (total == 0) {
                  return const EmptyStateView(title: 'No employee data yet.');
                }
                final keys = data.keys.toList();
                final sections = [
                  for (var i = 0; i < keys.length; i++)
                    if (data[keys[i]]! > 0)
                      PieChartSectionData(
                        value: data[keys[i]]!.toDouble(),
                        color: _colors[i % _colors.length],
                        title: '${((data[keys[i]]! / total) * 100).toStringAsFixed(0)}%',
                        titleStyle: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                        radius: 64,
                      ),
                ];

                return Column(
                  children: [
                    SizedBox(
                      height: 160,
                      child: PieChart(PieChartData(
                        sections: sections,
                        sectionsSpace: 3,
                        centerSpaceRadius: 32,
                      )),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < keys.length; i++)
                          _LegendDot(
                            color: _colors[i % _colors.length],
                            label: '${_labels[keys[i]] ?? keys[i]} (${data[keys[i]]})',
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelMedium),
      ],
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Recent leave requests
// ────────────────────────────────────────────────────────────────────────────

final _recentLeaveProvider = StreamProvider<List<Map<String, dynamic>>>((ref) {
  return ref
      .watch(firestoreProvider)
      .collection('leave_requests')
      .orderBy('requestedAt', descending: true)
      .limit(5)
      .snapshots()
      .map((snap) => snap.docs.map((d) => {'id': d.id, ...d.data()}).toList());
});

class _RecentLeaveTable extends ConsumerWidget {
  const _RecentLeaveTable();

  static const _statusColors = {
    'pending':   Color(0xFFF59E0B),
    'approved':  Color(0xFF10B981),
    'rejected':  Color(0xFFEF4444),
    'cancelled': Color(0xFF6B7280),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leaveAsync = ref.watch(_recentLeaveProvider);
    final isDesktop  = context.isDesktop;

    return leaveAsync.when(
      loading: () => const LoadingShimmer(itemCount: 3),
      error: (e, _) => ErrorView(
        message: 'Failed to load recent activity.',
        onRetry: () => ref.invalidate(_recentLeaveProvider),
      ),
      data: (requests) {
        if (requests.isEmpty) {
          return const EmptyStateView(title: 'No leave requests yet.');
        }

        if (isDesktop) {
          return Card(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('EMPLOYEE')),
                  DataColumn(label: Text('TYPE')),
                  DataColumn(label: Text('STATUS')),
                ],
                rows: [
                  for (final r in requests)
                    DataRow(cells: [
                      DataCell(Text(
                        (r['employeeName'] as String?) ?? 'Unknown',
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      )),
                      DataCell(Text(r['type'] as String? ?? '—')),
                      DataCell(_StatusChip(
                        status: r['status'] as String? ?? '',
                        color: _statusColors[r['status'] as String? ?? ''] ??
                            const Color(0xFF6B7280),
                      )),
                    ]),
                ],
              ),
            ),
          );
        }

        return Column(
          children: [
            for (final r in requests)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(
                    Icons.beach_access,
                    color: _statusColors[r['status'] as String? ?? ''] ??
                        Colors.grey,
                  ),
                  title: Text(
                    (r['employeeName'] as String?) ?? 'Unknown',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text('${r['type'] ?? ''} · ${r['status'] ?? ''}'),
                  trailing: _StatusChip(
                    status: r['status'] as String? ?? '',
                    color: _statusColors[r['status'] as String? ?? ''] ??
                        const Color(0xFF6B7280),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status, required this.color});
  final String status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Shared helpers
// ────────────────────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: Theme.of(context).textTheme.titleMedium);
  }
}
