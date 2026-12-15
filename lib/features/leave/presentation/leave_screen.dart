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
import '../domain/leave_request.dart';
import 'leave_providers.dart';
import 'leave_request_sheet.dart';

/// Leave screen: personal request history, a submit button, and, for
/// managers / HR, the pending approval queue with review actions.
///
/// Desktop: two-column side-by-side layout (queue left, history right).
/// Mobile/Tablet: tabbed layout with a request button at the top.
class LeaveScreen extends ConsumerWidget {
  const LeaveScreen({super.key});

  void _openRequestSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const LeaveRequestSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user      = ref.watch(currentUserProvider);
    final canReview = user?.canApproveLeave ?? false;

    ref.listen(leaveReviewControllerProvider, (_, next) {
      if (next.hasError) {
        final message = next.error is Failure
            ? (next.error as Failure).message
            : 'Review failed.';
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
      } else if (next.hasValue && !next.isRefreshing) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Request updated.')));
      }
    });

    if (context.isDesktop) {
      return _DesktopLayout(
        canReview:        canReview,
        onRequestLeave:   () => _openRequestSheet(context),
      );
    }

    return _MobileLayout(
      canReview:      canReview,
      onRequestLeave: () => _openRequestSheet(context),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Desktop two-column layout
// ────────────────────────────────────────────────────────────────────────────

class _DesktopLayout extends ConsumerWidget {
  const _DesktopLayout({
    required this.canReview,
    required this.onRequestLeave,
  });

  final bool canReview;
  final VoidCallback onRequestLeave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue   = ref.watch(pendingLeaveProvider);
    final history = ref.watch(myLeaveHistoryProvider);

    return SingleChildScrollView(
      padding: responsivePadding(context),
      child: ContentConstraint(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header row ──────────────────────────────────────────
            Row(
              children: [
                Text(
                  'Leave Management',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: onRequestLeave,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Request leave'),
                ),
              ],
            ),
            const SizedBox(height: 28),

            // ── Two-column body ──────────────────────────────────────
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left: approval queue (hr/manager) or my requests (employee)
                Expanded(
                  child: _SectionCard(
                    title:
                        canReview ? 'Pending approvals' : 'My requests',
                    icon:  canReview
                        ? Icons.pending_actions
                        : Icons.list_alt_outlined,
                    child: canReview
                        ? queue.when(
                            loading: () =>
                                const LoadingShimmer(itemCount: 3),
                            error: (e, _) => ErrorView(
                              message: e is Failure
                                  ? e.message
                                  : 'Failed to load queue.',
                              onRetry: () =>
                                  ref.invalidate(pendingLeaveProvider),
                            ),
                            data: (requests) =>
                                _PendingQueueList(requests: requests),
                          )
                        : history.when(
                            loading: () =>
                                const LoadingShimmer(itemCount: 3),
                            error: (e, _) => ErrorView(
                              message: e is Failure
                                  ? e.message
                                  : 'Failed to load requests.',
                              onRetry: () =>
                                  ref.invalidate(myLeaveHistoryProvider),
                            ),
                            data: (requests) => requests.isEmpty
                                ? const EmptyStateView(
                                    title: 'You have no leave requests yet.',
                                  )
                                : _RequestListBody(requests: requests),
                          ),
                  ),
                ),
                const SizedBox(width: 24),

                // Right: my history (always)
                Expanded(
                  child: _SectionCard(
                    title: 'My history',
                    icon:  Icons.history,
                    child: history.when(
                      loading: () =>
                          const LoadingShimmer(itemCount: 3),
                      error: (e, _) => ErrorView(
                        message: e is Failure
                            ? e.message
                            : 'Failed to load history.',
                        onRetry: () =>
                            ref.invalidate(myLeaveHistoryProvider),
                      ),
                      data: (requests) => requests.isEmpty
                          ? const EmptyStateView(
                              title: 'You have no leave requests yet.',
                            )
                          : _RequestListBody(requests: requests),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Mobile/Tablet tabbed layout
// ────────────────────────────────────────────────────────────────────────────

class _MobileLayout extends ConsumerWidget {
  const _MobileLayout({
    required this.canReview,
    required this.onRequestLeave,
  });

  final bool canReview;
  final VoidCallback onRequestLeave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue   = ref.watch(pendingLeaveProvider);
    final history = ref.watch(myLeaveHistoryProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onRequestLeave,
              icon: const Icon(Icons.add),
              label: const Text('Request leave'),
            ),
          ),
        ),
        Expanded(
          child: DefaultTabController(
            length: 2,
            child: Column(
              children: [
                TabBar(
                  tabs: [
                    Tab(
                      text: canReview
                          ? 'Pending approvals'
                          : 'My requests',
                    ),
                    const Tab(text: 'My history'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      // Tab 1
                      canReview
                          ? queue.when(
                              loading: () => const LoadingShimmer(),
                              error: (e, _) => ErrorView(
                                message: e is Failure
                                    ? e.message
                                    : 'Failed to load queue.',
                                onRetry: () =>
                                    ref.invalidate(pendingLeaveProvider),
                              ),
                              data: (r) => _PendingQueueList(requests: r),
                            )
                          : history.when(
                              loading: () => const LoadingShimmer(),
                              error: (e, _) => ErrorView(
                                message: e is Failure
                                    ? e.message
                                    : 'Failed to load requests.',
                                onRetry: () =>
                                    ref.invalidate(myLeaveHistoryProvider),
                              ),
                              data: (r) => r.isEmpty
                                  ? const EmptyStateView(
                                      title: 'You have no leave requests yet.',
                                    )
                                  : _RequestListBody(requests: r),
                            ),

                      // Tab 2 — always my history
                      history.when(
                        loading: () => const LoadingShimmer(),
                        error: (e, _) => ErrorView(
                          message: e is Failure
                              ? e.message
                              : 'Failed to load history.',
                          onRetry: () =>
                              ref.invalidate(myLeaveHistoryProvider),
                        ),
                        data: (r) => r.isEmpty
                            ? const EmptyStateView(
                                message:
                                    'You have no leave requests yet.',
                              )
                            : _RequestListBody(requests: r),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Shared card wrapper (desktop only)
// ────────────────────────────────────────────────────────────────────────────

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon,
                    size: 20,
                    color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Text(title,
                    style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Pending queue list
// ────────────────────────────────────────────────────────────────────────────

class _PendingQueueList extends ConsumerWidget {
  const _PendingQueueList({required this.requests});
  final List<LeaveRequest> requests;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (requests.isEmpty) {
      return const EmptyStateView(
        title: 'No pending leave requests. All caught up!',
      );
    }
    return Column(
      children: [
        for (final request in requests)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _PendingCard(request: request),
          ),
      ],
    );
  }
}

class _PendingCard extends ConsumerWidget {
  const _PendingCard({required this.request});
  final LeaveRequest request;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
        color: colorScheme.surfaceContainerLow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  request.employeeName,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              _LeaveTypeChip(type: request.type),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${formatDate(request.startDate)} → '
            '${formatDate(request.endDate)} '
            '(${request.workingDays} days)',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (request.reason != null && request.reason!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '"${request.reason}"',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontStyle: FontStyle.italic,
                  ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton.icon(
                onPressed: () => ref
                    .read(leaveReviewControllerProvider.notifier)
                    .review(request, LeaveStatus.rejected),
                icon: const Icon(Icons.close, size: 16),
                label: const Text('Reject'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  foregroundColor:
                      Theme.of(context).colorScheme.error,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () => ref
                    .read(leaveReviewControllerProvider.notifier)
                    .review(request, LeaveStatus.approved),
                icon: const Icon(Icons.check, size: 16),
                label: const Text('Approve'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  backgroundColor:
                      const Color(0xFF10B981),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Request list (my history / my requests)
// ────────────────────────────────────────────────────────────────────────────

class _RequestListBody extends StatelessWidget {
  const _RequestListBody({required this.requests});
  final List<LeaveRequest> requests;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: requests.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final request = requests[index];
        final color = switch (request.status) {
          LeaveStatus.pending   => Colors.orange,
          LeaveStatus.approved  => const Color(0xFF10B981),
          LeaveStatus.rejected  => Theme.of(context).colorScheme.error,
          LeaveStatus.cancelled => Colors.grey,
        };
        return ListTile(
          leading: CircleAvatar(
            radius: 20,
            backgroundColor: color.withValues(alpha: 0.12),
            child: Icon(Icons.beach_access, color: color, size: 18),
          ),
          title: Text(
            '${request.type.name.capitalize()} · ${request.workingDays} days',
          ),
          subtitle: Text(
            '${formatDate(request.startDate)} → '
            '${formatDate(request.endDate)}',
          ),
          trailing: _StatusChip(status: request.status),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: Theme.of(context)
                  .colorScheme
                  .outlineVariant
                  .withValues(alpha: 0.5),
            ),
          ),
        );
      },
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Small chips
// ────────────────────────────────────────────────────────────────────────────

class _LeaveTypeChip extends StatelessWidget {
  const _LeaveTypeChip({required this.type});
  final LeaveType type;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(type.name.capitalize()),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final LeaveStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      LeaveStatus.pending   => Colors.orange,
      LeaveStatus.approved  => const Color(0xFF10B981),
      LeaveStatus.rejected  => Theme.of(context).colorScheme.error,
      LeaveStatus.cancelled => Colors.grey,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.name.capitalize(),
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
// String capitalize helper
// ────────────────────────────────────────────────────────────────────────────

extension _Capitalize on String {
  String capitalize() =>
      isEmpty ? this : '${this[0].toUpperCase()}${substring(1)}';
}
