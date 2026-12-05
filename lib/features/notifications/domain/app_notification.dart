/// Categories that drive icon and routing behaviour in the notification UI.
enum NotificationType {
  leaveApproved,
  leaveRejected,
  expenseApproved,
  reviewDue,
  shiftAssigned,
  general,
}

/// In-app notification entity — framework-free.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.type,
    required this.isRead,
    required this.createdAt,
    this.data,
  });

  /// Firestore document id.
  final String id;

  /// UID of the recipient.
  final String userId;

  final String title;
  final String body;
  final NotificationType type;

  /// Whether the user has opened / acknowledged this notification.
  final bool isRead;

  /// Creation time, used for ordering newest-first.
  final DateTime createdAt;

  /// Optional payload (e.g. `{'leaveRequestId': 'abc'}`) for deep links.
  final Map<String, dynamic>? data;

  AppNotification copyWith({
    String? id,
    String? userId,
    String? title,
    String? body,
    NotificationType? type,
    bool? isRead,
    DateTime? createdAt,
    Map<String, dynamic>? data,
  }) {
    return AppNotification(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      body: body ?? this.body,
      type: type ?? this.type,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
      data: data ?? this.data,
    );
  }
}
