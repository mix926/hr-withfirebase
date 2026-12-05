import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_shimmer.dart';
import '../../auth/domain/user_permissions.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/leave_request.dart';
import 'leave_providers.dart';
import 'leave_request_sheet.dart';

/// Leave screen: personal request history, a submit button, and, for
/// managers / HR, the pending approval queue with review actions.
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
    final user = ref.watch(currentUserProvider);
    final canReview = user?.canApproveLeave ?? false;
    final queue = ref.watch(pendingLeaveProvider);
    final history = ref.watch(myLeaveHistoryProvider);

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

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _openRequestSheet(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Request leave'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: DefaultTabController(
            length: 2,
            child: Column(
              children: [
                TabBar(
                  tabs: [
                    Tab(text: canReview ? 'Pending approvals' : 'My requests'),
                    const Tab(text: 'My history'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      canReview
                          ? queue.when(
                              loading: () => const LoadingShimmer(),
                              error: (error, _) => ErrorView(
                                message: error is Failure
                                    ? error.message
                                    : 'Failed to load queue.',
                                onRetry: () => ref.invalidate(
                                      pendingLeaveProvider,
                                    ),
                              ),
                              data: (requests) =>
                                  _PendingQueue(requests: requests),
                            )
                          : history.when(
                              loading: () => const LoadingShimmer(),
                              error: (error, _) => ErrorView(
                                message: error is Failure
                                    ? error.message
                                    : 'Failed to load requests.',
                                onRetry: () => ref.invalidate(
                                      myLeaveHistoryProvider,
                                    ),
                              ),
                              data: (requests) => requests.isEmpty
                                  ? const EmptyStateView(
                                      message: 'You have no leave requests yet.',
                                    )
                                  : _RequestList(requests: requests),
                            ),
                      history.when(
                        loading: () => const LoadingShimmer(),
                        error: (error, _) => ErrorView(
                          message: error is Failure
                              ? error.message
                              : 'Failed to load history.',
                          onRetry: () =>
                              ref.invalidate(myLeaveHistoryProvider),
                        ),
                        data: (requests) => requests.isEmpty
                            ? const EmptyStateView(
                                message: 'You have no leave requests yet.',
                              )
                            : _RequestList(requests: requests),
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

class _PendingQueue extends ConsumerWidget {
  const _PendingQueue({required this.requests});

  final List<LeaveRequest> requests;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (requests.isEmpty) {
      return const EmptyStateView(
        message: 'No pending leave requests. All caught up!',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: requests.length,
      itemBuilder: (context, index) {
        final request = requests[index];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        request.employeeName,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Chip(
                      label: Text(request.type.name),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                Text(
                  '${formatDate(request.startDate)} → '
                  '${formatDate(request.endDate)} '
                  '(${request.workingDays} days)',
                ),
                if (request.reason != null && request.reason!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '“${request.reason}”',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => ref
                          .read(leaveReviewControllerProvider.notifier)
                          .review(request, LeaveStatus.rejected),
                      icon: const Icon(Icons.close),
                      label: const Text('Reject'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      // UI gating: only privileged roles get an enabled
                      // approval button (Practice Task 3).
                      onPressed: () => ref
                          .read(leaveReviewControllerProvider.notifier)
                          .review(request, LeaveStatus.approved),
                      icon: const Icon(Icons.check),
                      label: const Text('Approve'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RequestList extends StatelessWidget {
  const _RequestList({required this.requests});

  final List<LeaveRequest> requests;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: requests.length,
      itemBuilder: (context, index) {
        final request = requests[index];
        final color = switch (request.status) {
          LeaveStatus.pending => Colors.orange,
          LeaveStatus.approved => Colors.green,
          LeaveStatus.rejected => Colors.red,
          LeaveStatus.cancelled => Colors.grey,
        };
        return Card(
          child: ListTile(
            leading: Icon(Icons.beach_access, color: color),
            title: Text(
              '${request.type.name} · ${request.workingDays} days',
            ),
            subtitle: Text(
              '${formatDate(request.startDate)} → '
              '${formatDate(request.endDate)}',
            ),
            trailing: Chip(
              label: Text(request.status.name),
              visualDensity: VisualDensity.compact,
              backgroundColor: color.withValues(alpha: 0.15),
              side: BorderSide.none,
            ),
          ),
        );
      },
    );
  }
}
