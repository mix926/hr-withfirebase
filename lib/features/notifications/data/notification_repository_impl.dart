import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/failure.dart';
import '../domain/app_notification.dart';

/// Firestore-backed notification repository.
///
/// All writes use `FieldValue.serverTimestamp()` for `createdAt` so the
/// ordering in [watchAll] is deterministic across clients.
class NotificationRepositoryImpl {
  NotificationRepositoryImpl(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _col =>
      _firestore.collection('notifications');

  /// Serialises [AppNotification] to a Firestore-compatible map.
  Map<String, dynamic> _toMap(AppNotification n) => <String, dynamic>{
        'userId': n.userId,
        'title': n.title,
        'body': n.body,
        'type': n.type.name,
        'isRead': n.isRead,
        'createdAt': FieldValue.serverTimestamp(),
        'data': n.data,
      };

  /// Deserialises a Firestore document snapshot to [AppNotification].
  AppNotification _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return AppNotification(
      id: doc.id,
      userId: (d['userId'] as String?) ?? '',
      title: (d['title'] as String?) ?? '',
      body: (d['body'] as String?) ?? '',
      type: NotificationType.values.asNameMap()[d['type'] as String?] ??
          NotificationType.general,
      isRead: (d['isRead'] as bool?) ?? false,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      data: d['data'] as Map<String, dynamic>?,
    );
  }

  /// Live stream of unread notifications for [userId].
  Stream<List<AppNotification>> watchUnread(String userId) {
    return _col
        .where('userId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(_fromDoc).toList());
  }

  /// Live stream of all notifications for [userId], newest first.
  Stream<List<AppNotification>> watchAll(String userId) {
    return _col
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(_fromDoc).toList());
  }

  /// Marks a single notification as read.
  Future<void> markRead(String notificationId) {
    return _guard(
      () => _col.doc(notificationId).update({'isRead': true}),
    );
  }

  /// Marks all of a user's unread notifications as read in a single
  /// batched write.
  Future<void> markAllRead(String userId) {
    return _guard(() async {
      final snap = await _col
          .where('userId', isEqualTo: userId)
          .where('isRead', isEqualTo: false)
          .get();

      if (snap.docs.isEmpty) return;

      final batch = _firestore.batch();
      for (final doc in snap.docs) {
        batch.update(doc.reference, {'isRead': true});
      }
      await batch.commit();
    });
  }

  /// Writes a new notification document. The `createdAt` timestamp is
  /// set server-side so the recipient's stream picks it up in correct
  /// order.
  Future<void> sendNotification(AppNotification notification) {
    return _guard(() => _col.add(_toMap(notification)));
  }

  Future<T> _guard<T>(Future<T> Function() action) {
    return action().catchError((Object error, StackTrace stackTrace) {
      throw mapFirebaseError(error, stackTrace: stackTrace);
    });
  }
}
