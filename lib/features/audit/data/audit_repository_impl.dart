import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/failure.dart';
import '../domain/audit_log.dart';

/// Firestore-backed audit log repository.
///
/// [watchRecentLogs] opens a realtime stream suitable for the audit
/// screen. [writeLog] is called by other repositories immediately after
/// sensitive mutations so every privileged operation leaves a trail.
class AuditRepositoryImpl {
  AuditRepositoryImpl(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _col =>
      _firestore.collection('audit_logs');

  /// Serialises [AuditLog] to a Firestore map.
  Map<String, dynamic> _toMap(AuditLog log) => <String, dynamic>{
        'actorId': log.actorId,
        'actorName': log.actorName,
        'targetId': log.targetId,
        'targetName': log.targetName,
        'action': log.action.name,
        'details': log.details,
        'timestamp': FieldValue.serverTimestamp(),
      };

  /// Deserialises a Firestore document snapshot to [AuditLog].
  AuditLog _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return AuditLog(
      id: doc.id,
      actorId: (data['actorId'] as String?) ?? '',
      actorName: (data['actorName'] as String?) ?? '',
      targetId: (data['targetId'] as String?) ?? '',
      targetName: (data['targetName'] as String?) ?? '',
      action: AuditAction.values.asNameMap()[data['action'] as String?] ??
          AuditAction.employeeUpdated,
      details: (data['details'] as Map<String, dynamic>?) ?? const {},
      timestamp: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  /// Returns a live stream of the most recent [limit] audit entries,
  /// newest first.
  Stream<List<AuditLog>> watchRecentLogs({int limit = 50}) {
    return _col
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(_fromDoc).toList());
  }

  /// Persists one audit entry. The timestamp is set server-side so the
  /// ordering in [watchRecentLogs] is reliable.
  Future<void> writeLog(AuditLog log) {
    return _guard(() => _col.add(_toMap(log)));
  }

  Future<T> _guard<T>(Future<T> Function() action) {
    return action().catchError((Object error, StackTrace stackTrace) {
      throw mapFirebaseError(error, stackTrace: stackTrace);
    });
  }
}
