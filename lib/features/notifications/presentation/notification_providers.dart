import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/firebase_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/notification_repository_impl.dart';
import '../domain/app_notification.dart';

/// Dependency-injected notification repository.
final notificationRepositoryProvider =
    Provider<NotificationRepositoryImpl>((ref) {
  return NotificationRepositoryImpl(ref.watch(firestoreProvider));
});

/// Live stream of unread notifications for the current user.
///
/// Used for the badge count in the navigation shell.
final unreadNotificationsProvider =
    StreamProvider<List<AppNotification>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref
      .watch(notificationRepositoryProvider)
      .watchUnread(user.uid);
});

/// Live stream of all notifications for the current user, newest first.
final allNotificationsProvider =
    StreamProvider<List<AppNotification>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref
      .watch(notificationRepositoryProvider)
      .watchAll(user.uid);
});

/// Handles read mutations with loading/error state surfaced to the UI.
class NotificationController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  /// Marks a single notification as read.
  Future<void> markRead(String notificationId) {
    return _run(
      () => ref
          .read(notificationRepositoryProvider)
          .markRead(notificationId),
    );
  }

  /// Marks every unread notification for the current user as read.
  Future<void> markAllRead() {
    return _run(() async {
      final user = ref.read(currentUserProvider);
      if (user == null) throw UnauthenticatedFailure();
      await ref
          .read(notificationRepositoryProvider)
          .markAllRead(user.uid);
    });
  }

  Future<void> _run(Future<void> Function() action) {
    final future = action();
    return future.then((_) {
      if (ref.mounted) state = const AsyncData<void>(null);
    }).catchError((Object error, StackTrace stackTrace) {
      if (ref.mounted) state = AsyncError(error, stackTrace);
      throw error;
    });
  }
}

final notificationControllerProvider =
    AsyncNotifierProvider<NotificationController, void>(
  NotificationController.new,
);
