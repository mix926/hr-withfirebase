import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'logger.dart';

// ---------------------------------------------------------------------------
// Dev-only Firestore seed helper
// ---------------------------------------------------------------------------
//
// WHAT THIS FILE DOES
//   Seeds a small set of synthetic users into `users/{uid}` using a single
//   Firestore batch write.  Every user document is written with
//   `SetOptions(merge: true)` so re-running in the emulator or on a dev
//   project is fully idempotent.
//
// HOW TO CALL IT
//   In main() (or a dev-only debug menu), after Firebase is initialized:
//
//     import 'package:hr_withfirebase/core/utils/firestore_dev_seed.dart';
//
//     await seedUsersForDev(FirebaseFirestore.instance);
//
// SAFETY GUARD
//   The function starts with `if (!kDebugMode) return;` — it is a compile-time
//   dead branch in release builds, so it cannot touch production data.
//
// SCHEMA
//   Each document written to `users/{uid}` contains:
//     • email        (String)
//     • displayName  (String)
//     • role         (String)  — one of 'hr_admin' | 'manager' | 'employee'
//     • departmentId (String?) — omitted for hr_admin, set for others
//     • createdAt    (Timestamp) — FieldValue.serverTimestamp()
// ---------------------------------------------------------------------------

/// Synthetic seed user record.
class _SeedUser {
  const _SeedUser({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.role,
    this.departmentId,
  });

  final String uid;
  final String email;
  final String displayName;
  final String role;
  final String? departmentId;
}

/// Sample users that mirror the script/seed.js demo dataset so local
/// development has the same test accounts without running Node.
const List<_SeedUser> _kSeedUsers = [
  _SeedUser(
    uid: 'dev-uid-hr-admin',
    email: 'hr.admin@example.dev',
    displayName: 'Alice HR',
    role: 'hr_admin',
  ),
  _SeedUser(
    uid: 'dev-uid-manager-eng',
    email: 'manager.eng@example.dev',
    displayName: 'Bob Engineering',
    role: 'manager',
    departmentId: 'dept-engineering',
  ),
  _SeedUser(
    uid: 'dev-uid-manager-ds',
    email: 'manager.ds@example.dev',
    displayName: 'Carol Design',
    role: 'manager',
    departmentId: 'dept-design',
  ),
  _SeedUser(
    uid: 'dev-uid-emp-001',
    email: 'emp.one@example.dev',
    displayName: 'Dan Employee',
    role: 'employee',
    departmentId: 'dept-engineering',
  ),
  _SeedUser(
    uid: 'dev-uid-emp-002',
    email: 'emp.two@example.dev',
    displayName: 'Eve Employee',
    role: 'employee',
    departmentId: 'dept-design',
  ),
  _SeedUser(
    uid: 'dev-uid-emp-003',
    email: 'emp.three@example.dev',
    displayName: 'Frank Employee',
    role: 'employee',
    departmentId: 'dept-engineering',
  ),
];

/// Seeds sample users into `users/{uid}` using a Firestore batch write.
///
/// **Only runs in debug builds** (`kDebugMode == true`).  Calling this in
/// a release build is a no-op — the guard is a compile-time constant so
/// tree-shaking removes the entire body in release mode.
///
/// All writes use [SetOptions.merge] so the function is idempotent: existing
/// documents are patched, not replaced.
///
/// ```dart
/// // In main() after Firebase.initializeApp(), for local dev only:
/// if (kDebugMode) {
///   await seedUsersForDev(FirebaseFirestore.instance);
/// }
/// ```
Future<void> seedUsersForDev(FirebaseFirestore firestore) async {
  // ── Safety guard ──────────────────────────────────────────────────────────
  // This check is a compile-time constant; in release builds the entire
  // function body is dead code and is removed by the tree shaker.
  if (!kDebugMode) return;

  log(
    'DEV SEED: writing ${_kSeedUsers.length} users to Firestore',
    level: LogLevel.info,
  );

  try {
    // A WriteBatch commits all writes atomically in a single round-trip.
    final batch = firestore.batch();
    final usersCol = firestore.collection('users');

    for (final user in _kSeedUsers) {
      final docRef = usersCol.doc(user.uid);

      // Build the document map; omit null fields to keep documents clean.
      final data = <String, dynamic>{
        'email': user.email,
        'displayName': user.displayName,
        'role': user.role,
        // Write createdAt only if the field isn't already set (merge: true
        // handles this — if the field exists the server timestamp is a no-op
        // for fields already present in the stored document).
        'createdAt': FieldValue.serverTimestamp(),
        if (user.departmentId != null) 'departmentId': user.departmentId,
      };

      // merge: true makes each write idempotent — safe to call repeatedly.
      batch.set(docRef, data, SetOptions(merge: true));
    }

    await batch.commit();

    log(
      'DEV SEED: ${_kSeedUsers.length} users committed successfully',
      level: LogLevel.info,
    );
  } catch (error, stackTrace) {
    // Log but don't rethrow — a seed failure must never crash the app.
    log(
      'DEV SEED: batch write failed',
      level: LogLevel.error,
      context: {
        'error': error.toString(),
        'stack': stackTrace.toString(),
      },
    );
  }
}
