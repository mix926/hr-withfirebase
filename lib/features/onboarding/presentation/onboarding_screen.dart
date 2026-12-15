import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_shimmer.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../../auth/domain/user_permissions.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/onboarding_task.dart';
import 'onboarding_providers.dart';

/// Onboarding checklist screen.
///
/// Shows tasks grouped by [OnboardingCategory] with a per-category
/// [LinearProgressIndicator] and an overall progress bar at the top.
/// HR admins can assign tasks (create defaults) via the FAB.
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final isHr = user?.canEditEmployeeProfiles ?? false;
    final async = ref.watch(myOnboardingProvider);
    final ctrlState = ref.watch(onboardingControllerProvider);

    ref.listen(onboardingControllerProvider, (_, next) {
      if (!context.mounted) return;
      if (next.hasError) {
        final msg = next.error is Failure
            ? (next.error as Failure).message
            : 'Operation failed.';
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(msg)));
      }
    });

    // No inner Scaffold — AppShell already provides one.
    return Stack(
      children: [
        Positioned.fill(
          child: async.when(
            loading: () => const LoadingShimmer(),
            error: (error, _) => ErrorView(
              message:
                  error is Failure ? error.message : 'Failed to load tasks.',
              onRetry: () => ref.invalidate(myOnboardingProvider),
            ),
            data: (tasks) {
              if (tasks.isEmpty) {
                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const EmptyStateView(
                      title: 'No onboarding tasks assigned yet.',
                    ),
                    if (isHr && user != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: FilledButton.icon(
                          onPressed: ctrlState.isLoading
                              ? null
                              : () => ref
                                  .read(onboardingControllerProvider.notifier)
                                  .createDefaultTasks(user.uid),
                          icon: const Icon(Icons.playlist_add),
                          label: const Text('Create default tasks'),
                        ),
                      ),
                  ],
                );
              }
              return _ChecklistBody(tasks: tasks);
            },
          ),
        ),
        if (isHr)
          Positioned(
            bottom: 16,
            right: 16,
            child: FloatingActionButton(
              tooltip: 'Assign tasks',
              onPressed: ctrlState.isLoading
                  ? null
                  : () => _showAssignDialog(context, ref),
              child: ctrlState.isLoading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.add_task),
            ),
          ),
      ],
    );
  }

  void _showAssignDialog(BuildContext context, WidgetRef ref) {
    final employeeIdController = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Assign default tasks'),
        content: TextField(
          controller: employeeIdController,
          decoration: const InputDecoration(
            labelText: 'Employee ID',
            hintText: 'Enter employee UID',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final id = employeeIdController.text.trim();
              if (id.isNotEmpty) {
                ref
                    .read(onboardingControllerProvider.notifier)
                    .createDefaultTasks(id);
              }
              Navigator.of(ctx).pop();
            },
            child: const Text('Assign'),
          ),
        ],
      ),
    );
  }
}

// ── Checklist body ───────────────────────────────────────────────────────────

class _ChecklistBody extends StatelessWidget {
  const _ChecklistBody({required this.tasks});

  final List<OnboardingTask> tasks;

  @override
  Widget build(BuildContext context) {
    final completed = tasks.where((t) => t.isCompleted).length;
    final total = tasks.length;

    // Group by category preserving enum declaration order.
    final grouped = <OnboardingCategory, List<OnboardingTask>>{};
    for (final cat in OnboardingCategory.values) {
      final inCat = tasks.where((t) => t.category == cat).toList();
      if (inCat.isNotEmpty) grouped[cat] = inCat;
    }

    return SingleChildScrollView(
      padding: responsivePadding(context),
      child: ContentConstraint(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Overall progress card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Overall progress',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          '$completed / $total',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: total == 0 ? 0 : completed / total,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Per-category groups — grid on desktop, stacked on mobile
            AdaptiveGrid(
              mobileColumns:  1,
              tabletColumns:  2,
              desktopColumns: 2,
              spacing:        16,
              children: [
                for (final entry in grouped.entries)
                  _CategorySection(
                    category: entry.key,
                    tasks:    entry.value,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Category section ─────────────────────────────────────────────────────────

class _CategorySection extends StatelessWidget {
  const _CategorySection({required this.category, required this.tasks});

  final OnboardingCategory category;
  final List<OnboardingTask> tasks;

  String get _label => switch (category) {
        OnboardingCategory.documents => 'Documents',
        OnboardingCategory.it => 'IT Setup',
        OnboardingCategory.orientation => 'Orientation',
        OnboardingCategory.training => 'Training',
        OnboardingCategory.compliance => 'Compliance',
      };

  IconData get _icon => switch (category) {
        OnboardingCategory.documents => Icons.description_outlined,
        OnboardingCategory.it => Icons.computer_outlined,
        OnboardingCategory.orientation => Icons.explore_outlined,
        OnboardingCategory.training => Icons.school_outlined,
        OnboardingCategory.compliance => Icons.verified_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final done = tasks.where((t) => t.isCompleted).length;
    final total = tasks.length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          // Category header + progress
          Row(
            children: [
              Icon(_icon, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _label,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              Text(
                '$done / $total',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: total == 0 ? 0 : done / total,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
          ),
          const SizedBox(height: 8),

          // Task rows
          for (final task in tasks)
            _TaskRow(task: task),
        ],
        ),
      ),
    );
  }
}

// ── Task row ─────────────────────────────────────────────────────────────────

class _TaskRow extends ConsumerWidget {
  const _TaskRow({required this.task});

  final OnboardingTask task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Checkbox(
        value: task.isCompleted,
        onChanged: task.isCompleted
            ? null
            : (_) => ref
                .read(onboardingControllerProvider.notifier)
                .completeTask(task.id),
      ),
      title: Text(
        task.title,
        style: task.isCompleted
            ? const TextStyle(
                decoration: TextDecoration.lineThrough,
                color: Colors.grey,
              )
            : null,
      ),
      subtitle: task.description != null && task.description!.isNotEmpty
          ? Text(
              task.description!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            )
          : null,
      trailing: task.dueDate != null
          ? _DueDateChip(dueDate: task.dueDate!, isCompleted: task.isCompleted)
          : null,
    );
  }
}

class _DueDateChip extends StatelessWidget {
  const _DueDateChip({required this.dueDate, required this.isCompleted});

  final DateTime dueDate;
  final bool isCompleted;

  @override
  Widget build(BuildContext context) {
    final overdue = !isCompleted && dueDate.isBefore(DateTime.now());
    return Chip(
      label: Text(formatDate(dueDate)),
      visualDensity: VisualDensity.compact,
      backgroundColor: isCompleted
          ? Colors.green.withValues(alpha: 0.15)
          : overdue
              ? Colors.red.withValues(alpha: 0.15)
              : null,
      side: BorderSide.none,
      labelStyle: TextStyle(
        color: isCompleted
            ? Colors.green
            : overdue
                ? Colors.red
                : null,
        fontSize: 11,
      ),
    );
  }
}
