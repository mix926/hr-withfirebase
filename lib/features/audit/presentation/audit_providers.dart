import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase_providers.dart';
import '../data/audit_repository_impl.dart';
import '../domain/audit_log.dart';

/// Dependency-injected audit repository.
final auditRepositoryProvider = Provider<AuditRepositoryImpl>((ref) {
  return AuditRepositoryImpl(ref.watch(firestoreProvider));
});

/// Live stream of the 50 most recent audit log entries.
final recentAuditLogsProvider = StreamProvider<List<AuditLog>>((ref) {
  return ref.watch(auditRepositoryProvider).watchRecentLogs();
});
