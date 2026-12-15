import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_shimmer.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../domain/app_notification.dart';
import 'notification_providers.dart';

/// Full notification list screen.
///
/// Each tile shows an icon, title, body, and a relative timestamp.
/// Tapping a tile marks it as read. The AppBar action marks all as read.
/// Unread items have a distinct background tint.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allAsync = ref.watch(allNotificationsProvider);
    final controller = ref.read(notificationControllerProvider.notifier);

    ref.listen(notificationControllerProvider, (_, next) {
      if (next.hasError) {
        final message = next.error is Failure
            ? (next.error as Failure).message
            : 'Could not update notification.';
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
      }
    });

    // No inner Scaffold — AppShell already provides one.
    return Column(
      children: [
        // "Mark all read" action — centered and constrained on wide screens
        ContentConstraint(
          maxWidth: kNarrowMaxWidth,
          child: Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: TextButton.icon(
                onPressed: () => controller.markAllRead(),
                icon: const Icon(Icons.done_all),
                label: const Text('Mark all read'),
              ),
            ),
          ),
        ),
        Expanded(
          child: allAsync.when(
            loading: () => const LoadingShimmer(),
            error: (error, _) => ErrorView(
              message: error is Failure
                  ? error.message
                  : 'Failed to load notifications.',
              onRetry: () => ref.invalidate(allNotificationsProvider),
            ),
            data: (notifications) {
              if (notifications.isEmpty) {
                return const EmptyStateView(title: 'No notifications yet.');
              }
              // On wide screens, center the list and cap its width.
              return ListView.builder(
                padding: EdgeInsets.symmetric(
                  horizontal: context.isDesktop
                      ? (MediaQuery.sizeOf(context).width - kNarrowMaxWidth)
                              .clamp(0.0, double.infinity) /
                          2
                      : 0,
                ),
                itemCount: notifications.length,
                itemBuilder: (context, index) {
                  final n = notifications[index];
                  return _NotificationTile(
                    notification: n,
                    onTap: () {
                      if (!n.isRead) {
                        controller.markRead(n.id);
                      }
                    },
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Single notification tile
// ────────────────────────────────────────────────────────────────────────────

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.notification,
    required this.onTap,
  });

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final unreadBg = colorScheme.primaryContainer.withValues(alpha: 0.25);

    return InkWell(
      onTap: onTap,
      child: Container(
        color: notification.isRead ? null : unreadBg,
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor:
                _typeColor(notification.type).withValues(alpha: 0.15),
            child: Icon(
              _typeIcon(notification.type),
              color: _typeColor(notification.type),
              size: 20,
            ),
          ),
          title: Text(
            notification.title,
            style: TextStyle(
              fontWeight:
                  notification.isRead ? FontWeight.normal : FontWeight.w600,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(notification.body),
              const SizedBox(height: 2),
              Text(
                _relativeTime(notification.createdAt),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
          isThreeLine: true,
          trailing: notification.isRead
              ? null
              : Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                ),
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Helpers
// ────────────────────────────────────────────────────────────────────────────

IconData _typeIcon(NotificationType type) => switch (type) {
      NotificationType.leaveApproved => Icons.check_circle_outline,
      NotificationType.leaveRejected => Icons.cancel_outlined,
      NotificationType.expenseApproved => Icons.receipt_long_outlined,
      NotificationType.reviewDue => Icons.rate_review_outlined,
      NotificationType.shiftAssigned => Icons.schedule_outlined,
      NotificationType.general => Icons.notifications_outlined,
    };

Color _typeColor(NotificationType type) => switch (type) {
      NotificationType.leaveApproved => Colors.green,
      NotificationType.leaveRejected => Colors.red,
      NotificationType.expenseApproved => Colors.teal,
      NotificationType.reviewDue => Colors.orange,
      NotificationType.shiftAssigned => Colors.blue,
      NotificationType.general => Colors.grey,
    };

String _relativeTime(DateTime dt) {
  final diff = DateTime.now().difference(dt);
  if (diff.inSeconds < 60) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return '${(diff.inDays / 7).floor()}w ago';
}
