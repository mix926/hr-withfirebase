import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_shimmer.dart';
import '../../auth/domain/user_permissions.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/performance_review.dart';
import 'performance_providers.dart';

/// Top-level performance screen.
///
/// Employees see their own reviews.  Managers and HR admins additionally
/// see a "Team" tab populated by [teamReviewsProvider].
class PerformanceScreen extends ConsumerWidget {
  const PerformanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final canManage = user?.canApproveLeave ?? false;

    ref.listen(performanceControllerProvider, (_, next) {
      if (!context.mounted) return;
      if (next.hasError) {
        final msg = next.error is Failure
            ? (next.error as Failure).message
            : 'Operation failed.';
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(msg)));
      } else if (next.hasValue && !next.isLoading) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Review saved.')));
      }
    });

    // No inner Scaffold — AppShell already provides one.
    if (!canManage) {
      return Consumer(builder: (context, ref, _) {
        return _ReviewList(
          reviews: ref.watch(myReviewsProvider),
          onRetry: () => ref.invalidate(myReviewsProvider),
        );
      });
    }

    return Stack(
      children: [
        Positioned.fill(
          child: DefaultTabController(
            length: 2,
            child: Column(
              children: [
                const TabBar(
                  tabs: [
                    Tab(text: 'My Reviews'),
                    Tab(text: 'Team'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      Consumer(builder: (context, ref, _) {
                        return _ReviewList(
                          reviews: ref.watch(myReviewsProvider),
                          onRetry: () => ref.invalidate(myReviewsProvider),
                        );
                      }),
                      Consumer(builder: (context, ref, _) {
                        return _ReviewList(
                          reviews: ref.watch(teamReviewsProvider),
                          onRetry: () => ref.invalidate(teamReviewsProvider),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          bottom: 16,
          right: 16,
          child: FloatingActionButton(
            tooltip: 'New review',
            onPressed: () => _openReviewForm(context, ref, null),
            child: const Icon(Icons.add),
          ),
        ),
      ],
    );
  }

  void _openReviewForm(
    BuildContext context,
    WidgetRef ref,
    PerformanceReview? existing,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => PerformanceReviewForm(existing: existing),
    );
  }
}

// ── Review list ─────────────────────────────────────────────────────────────

class _ReviewList extends ConsumerWidget {
  const _ReviewList({required this.reviews, required this.onRetry});

  final AsyncValue<List<PerformanceReview>> reviews;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = reviews;
    return async.when(
      loading: () => const LoadingShimmer(),
      error: (error, _) => ErrorView(
        message:
            error is Failure ? error.message : 'Failed to load reviews.',
        onRetry: onRetry,
      ),
      data: (reviews) {
        if (reviews.isEmpty) {
          return const EmptyStateView(
            message: 'No performance reviews yet.',
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: reviews.length,
          itemBuilder: (context, i) =>
              _ReviewCard(review: reviews[i]),
        );
      },
    );
  }
}

// ── Review card ──────────────────────────────────────────────────────────────

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});

  final PerformanceReview review;

  Color _statusColor(ReviewStatus s) => switch (s) {
        ReviewStatus.draft => Colors.orange,
        ReviewStatus.submitted => Colors.blue,
        ReviewStatus.acknowledged => Colors.green,
      };

  @override
  Widget build(BuildContext context) {
    final score = review.weightedScore;
    final pct = (score * 100).toStringAsFixed(1);
    return Card(
      child: ListTile(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                PerformanceReviewDetailScreen(review: review),
          ),
        ),
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          child: Text(
            pct,
            style: const TextStyle(fontSize: 11),
          ),
        ),
        title: Text(
          '${_periodLabel(review.period)} ${review.year}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        subtitle: Text(review.employeeName),
        trailing: Chip(
          label: Text(review.status.name),
          visualDensity: VisualDensity.compact,
          backgroundColor:
              _statusColor(review.status).withValues(alpha: 0.15),
          side: BorderSide.none,
        ),
      ),
    );
  }

  String _periodLabel(ReviewPeriod p) => switch (p) {
        ReviewPeriod.q1 => 'Q1',
        ReviewPeriod.q2 => 'Q2',
        ReviewPeriod.q3 => 'Q3',
        ReviewPeriod.q4 => 'Q4',
        ReviewPeriod.annual => 'Annual',
        ReviewPeriod.probation => 'Probation',
      };
}

// ── Detail screen ────────────────────────────────────────────────────────────

class PerformanceReviewDetailScreen extends ConsumerWidget {
  const PerformanceReviewDetailScreen({super.key, required this.review});

  final PerformanceReview review;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final canSubmit =
        (user?.canApproveLeave ?? false) && review.isDraft;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${_periodLabel(review.period)} ${review.year}',
        ),
        actions: [
          if (canSubmit)
            TextButton(
              onPressed: () async {
                final ok = await ref
                    .read(performanceControllerProvider.notifier)
                    .submitReview(review.id);
                if (ok && context.mounted) Navigator.of(context).pop();
              },
              child: const Text('Submit'),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Header
          _SectionHeader('Employee: ${review.employeeName}'),
          Text(
            'Created ${formatDate(review.createdAt)}'
            '${review.submittedAt != null ? ' · Submitted ${formatDate(review.submittedAt)}' : ''}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),

          // KPI table
          _SectionHeader('Key Performance Indicators'),
          const SizedBox(height: 8),
          _KpiTable(kpis: review.kpis),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                'Weighted score: '
                '${(review.weightedScore * 100).toStringAsFixed(1)} %',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Overall rating
          _SectionHeader('Overall Rating'),
          const SizedBox(height: 8),
          _StarRating(rating: review.overallRating),
          const SizedBox(height: 20),

          // Comments
          _SectionHeader('Comments'),
          const SizedBox(height: 8),
          Text(review.comments.isEmpty ? '—' : review.comments),
        ],
      ),
    );
  }

  String _periodLabel(ReviewPeriod p) => switch (p) {
        ReviewPeriod.q1 => 'Q1',
        ReviewPeriod.q2 => 'Q2',
        ReviewPeriod.q3 => 'Q3',
        ReviewPeriod.q4 => 'Q4',
        ReviewPeriod.annual => 'Annual',
        ReviewPeriod.probation => 'Probation',
      };
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context)
          .textTheme
          .titleSmall
          ?.copyWith(fontWeight: FontWeight.bold),
    );
  }
}

class _KpiTable extends StatelessWidget {
  const _KpiTable({required this.kpis});

  final List<KPI> kpis;

  @override
  Widget build(BuildContext context) {
    if (kpis.isEmpty) {
      return const Text('No KPIs recorded.');
    }
    return Table(
      columnWidths: const {
        0: FlexColumnWidth(3),
        1: FlexColumnWidth(1),
        2: FlexColumnWidth(1),
        3: FlexColumnWidth(1),
      },
      border: TableBorder.all(
        color: Theme.of(context).dividerColor,
        borderRadius: BorderRadius.circular(4),
      ),
      children: [
        TableRow(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
          children: const [
            _TableCell('Title', isHeader: true),
            _TableCell('Target', isHeader: true),
            _TableCell('Actual', isHeader: true),
            _TableCell('Score', isHeader: true),
          ],
        ),
        for (final k in kpis)
          TableRow(
            children: [
              _TableCell(k.title),
              _TableCell(k.target.toStringAsFixed(1)),
              _TableCell(k.actual.toStringAsFixed(1)),
              _TableCell(
                '${(k.score * 100).toStringAsFixed(1)} %',
              ),
            ],
          ),
      ],
    );
  }
}

class _TableCell extends StatelessWidget {
  const _TableCell(this.text, {this.isHeader = false});
  final String text;
  final bool isHeader;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Text(
        text,
        style: isHeader
            ? Theme.of(context)
                .textTheme
                .labelMedium
                ?.copyWith(fontWeight: FontWeight.bold)
            : null,
      ),
    );
  }
}

class _StarRating extends StatelessWidget {
  const _StarRating({required this.rating});

  final double rating;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (int i = 1; i <= 5; i++)
          Icon(
            i <= rating
                ? Icons.star_rounded
                : (i - 0.5 <= rating
                    ? Icons.star_half_rounded
                    : Icons.star_outline_rounded),
            color: Colors.amber,
            size: 28,
          ),
        const SizedBox(width: 8),
        Text(
          rating.toStringAsFixed(1),
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ],
    );
  }
}

// ── Review form (bottom sheet) ───────────────────────────────────────────────

class PerformanceReviewForm extends ConsumerStatefulWidget {
  const PerformanceReviewForm({super.key, this.existing});

  final PerformanceReview? existing;

  @override
  ConsumerState<PerformanceReviewForm> createState() =>
      _PerformanceReviewFormState();
}

class _PerformanceReviewFormState
    extends ConsumerState<PerformanceReviewForm> {
  final _formKey = GlobalKey<FormState>();

  late ReviewPeriod _period;
  late int _year;
  late double _rating;
  final _commentsController = TextEditingController();
  final _employeeIdController = TextEditingController();
  final _employeeNameController = TextEditingController();

  final List<_KpiEntry> _kpiEntries = [];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _period = e?.period ?? ReviewPeriod.annual;
    _year = e?.year ?? DateTime.now().year;
    _rating = e?.overallRating ?? 3.0;
    _commentsController.text = e?.comments ?? '';
    _employeeIdController.text = e?.employeeId ?? '';
    _employeeNameController.text = e?.employeeName ?? '';

    if (e != null) {
      _kpiEntries.addAll(e.kpis.map(
        (k) => _KpiEntry(
          titleController: TextEditingController(text: k.title),
          targetController:
              TextEditingController(text: k.target.toString()),
          actualController:
              TextEditingController(text: k.actual.toString()),
          weightController:
              TextEditingController(text: k.weight.toString()),
        ),
      ));
    } else {
      _addKpi();
    }
  }

  @override
  void dispose() {
    _commentsController.dispose();
    _employeeIdController.dispose();
    _employeeNameController.dispose();
    for (final e in _kpiEntries) {
      e.dispose();
    }
    super.dispose();
  }

  void _addKpi() {
    setState(() {
      _kpiEntries.add(_KpiEntry(
        titleController: TextEditingController(),
        targetController: TextEditingController(text: '100'),
        actualController: TextEditingController(text: '0'),
        weightController: TextEditingController(text: '0.2'),
      ));
    });
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final kpis = _kpiEntries.map((e) {
      return KPI(
        title: e.titleController.text.trim(),
        target: double.tryParse(e.targetController.text) ?? 1.0,
        actual: double.tryParse(e.actualController.text) ?? 0.0,
        weight: double.tryParse(e.weightController.text) ?? 0.0,
      );
    }).toList();

    final user = ref.read(currentUserProvider);
    final review = PerformanceReview(
      id: widget.existing?.id ?? '',
      employeeId: _employeeIdController.text.trim(),
      employeeName: _employeeNameController.text.trim(),
      reviewerId: user?.uid ?? '',
      period: _period,
      year: _year,
      kpis: kpis,
      overallRating: _rating,
      comments: _commentsController.text.trim(),
      status: widget.existing?.status ?? ReviewStatus.draft,
      createdAt: widget.existing?.createdAt ?? DateTime.now(),
      submittedAt: widget.existing?.submittedAt,
    );

    final ok = await ref
        .read(performanceControllerProvider.notifier)
        .saveReview(review);
    if (ok && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final saving =
        ref.watch(performanceControllerProvider).isLoading;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.existing == null
                    ? 'New Performance Review'
                    : 'Edit Review',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),

              // Employee
              TextFormField(
                controller: _employeeIdController,
                decoration:
                    const InputDecoration(labelText: 'Employee ID'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _employeeNameController,
                decoration:
                    const InputDecoration(labelText: 'Employee name'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),

              // Period + year
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<ReviewPeriod>(
                      initialValue: _period,
                      decoration:
                          const InputDecoration(labelText: 'Period'),
                      items: ReviewPeriod.values
                          .map((p) => DropdownMenuItem(
                                value: p,
                                child: Text(p.name.toUpperCase()),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _period = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      initialValue: _year.toString(),
                      decoration:
                          const InputDecoration(labelText: 'Year'),
                      keyboardType: TextInputType.number,
                      validator: (v) =>
                          int.tryParse(v ?? '') == null ? 'Invalid' : null,
                      onChanged: (v) =>
                          _year = int.tryParse(v) ?? _year,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // KPIs
              Row(
                children: [
                  Text(
                    'KPIs',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: _addKpi,
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Add KPI'),
                  ),
                ],
              ),
              for (int i = 0; i < _kpiEntries.length; i++)
                _KpiEntryRow(
                  entry: _kpiEntries[i],
                  onRemove: _kpiEntries.length > 1
                      ? () => setState(() => _kpiEntries.removeAt(i))
                      : null,
                ),
              const SizedBox(height: 16),

              // Overall rating
              Text(
                'Overall rating: ${_rating.toStringAsFixed(1)}',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Slider(
                value: _rating,
                min: 1,
                max: 5,
                divisions: 8,
                label: _rating.toStringAsFixed(1),
                onChanged: (v) => setState(() => _rating = v),
              ),
              const SizedBox(height: 8),

              // Comments
              TextFormField(
                controller: _commentsController,
                decoration:
                    const InputDecoration(labelText: 'Comments'),
                maxLines: 3,
              ),
              const SizedBox(height: 20),

              FilledButton(
                onPressed: saving ? null : _save,
                child: saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child:
                            CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save review'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KpiEntry {
  _KpiEntry({
    required this.titleController,
    required this.targetController,
    required this.actualController,
    required this.weightController,
  });

  final TextEditingController titleController;
  final TextEditingController targetController;
  final TextEditingController actualController;
  final TextEditingController weightController;

  void dispose() {
    titleController.dispose();
    targetController.dispose();
    actualController.dispose();
    weightController.dispose();
  }
}

class _KpiEntryRow extends StatelessWidget {
  const _KpiEntryRow({required this.entry, this.onRemove});

  final _KpiEntry entry;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: TextFormField(
              controller: entry.titleController,
              decoration: const InputDecoration(
                labelText: 'KPI title',
                isDense: true,
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: TextFormField(
              controller: entry.targetController,
              decoration: const InputDecoration(
                labelText: 'Target',
                isDense: true,
              ),
              keyboardType: TextInputType.number,
              validator: (v) =>
                  double.tryParse(v ?? '') == null ? 'Invalid' : null,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: TextFormField(
              controller: entry.actualController,
              decoration: const InputDecoration(
                labelText: 'Actual',
                isDense: true,
              ),
              keyboardType: TextInputType.number,
              validator: (v) =>
                  double.tryParse(v ?? '') == null ? 'Invalid' : null,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: TextFormField(
              controller: entry.weightController,
              decoration: const InputDecoration(
                labelText: 'Weight',
                isDense: true,
              ),
              keyboardType: TextInputType.number,
              validator: (v) {
                final d = double.tryParse(v ?? '');
                if (d == null) return 'Invalid';
                if (d < 0 || d > 1) return '0–1';
                return null;
              },
            ),
          ),
          if (onRemove != null)
            IconButton(
              icon: const Icon(Icons.remove_circle_outline, size: 20),
              onPressed: onRemove,
              padding: const EdgeInsets.only(top: 8),
            ),
        ],
      ),
    );
  }
}
