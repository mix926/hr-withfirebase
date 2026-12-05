/// Sensitive operations that are tracked in the audit log.
enum AuditAction {
  roleChanged,
  salaryUpdated,
  leaveApproved,
  leaveRejected,
  employeeCreated,
  employeeUpdated,
  expenseApproved,
}

/// Immutable record of a single sensitive operation performed in the system.
class AuditLog {
  const AuditLog({
    required this.id,
    required this.actorId,
    required this.actorName,
    required this.targetId,
    required this.targetName,
    required this.action,
    required this.details,
    required this.timestamp,
  });

  /// Firestore document id.
  final String id;

  /// UID of the user who performed the action.
  final String actorId;

  /// Display name of the actor, denormalised for read efficiency.
  final String actorName;

  /// UID / document id of the entity that was acted upon.
  final String targetId;

  /// Display name of the target entity.
  final String targetName;

  /// Type of operation performed.
  final AuditAction action;

  /// Free-form key-value pairs describing the change (e.g. previous and
  /// new values for a role change).
  final Map<String, dynamic> details;

  /// Wall-clock time the event occurred, stored server-side.
  final DateTime timestamp;
}
