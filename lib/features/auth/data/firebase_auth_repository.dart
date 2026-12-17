import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/errors/failure.dart';
import '../../../core/utils/logger.dart';
import '../domain/auth_repository.dart';
import '../domain/user.dart';

/// Concrete [AuthRepository] backed by Firebase Auth + Cloud Firestore.
///
/// Role resolution order: Firebase Custom Claims (`role` claim) first,
/// falling back to the `users/{uid}` Firestore document, defaulting to
/// [UserRole.employee].
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth, this._firestore);

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  // ── watchSession ──────────────────────────────────────────────────────────
  // FIX: asyncMap used to re-throw inside the stream, which permanently puts
  // the StreamProvider into an error state and breaks the router redirect
  // guard forever (the stream never emits a new value after an error).
  //
  // The fix: catch ALL exceptions inside asyncMap and emit null (signed-out
  // equivalent) so the router can send the user to /login for a clean retry.
  // A separate log entry records the failure for diagnostics.
  @override
  Stream<AuthenticatedUser?> watchSession() {
    return _auth.authStateChanges().asyncMap((user) async {
      if (user == null) return null;
      try {
        return await _resolveProfile(user);
      } catch (error) {
        log(
          'session bootstrap failed — emitting null so router can recover',
          level: LogLevel.error,
          context: {
            'uid': user.uid,
            'error': error.toString(),
          },
        );
        return null;
      }
    });
  }

  // ── signIn ────────────────────────────────────────────────────────────────
  // FIX: the original code wrapped an async call in a synchronous try/catch,
  // meaning the catch block ran synchronously before the Future resolved and
  // therefore never caught async Firebase errors.
  //
  // Fix: make the method fully async so await + try/catch work correctly.
  @override
  Future<AuthenticatedUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return await _resolveProfile(cred.user!);
    } catch (error, stackTrace) {
      throw mapFirebaseError(error, stackTrace: stackTrace);
    }
  }

  // ── signOut ───────────────────────────────────────────────────────────────
  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (error, stackTrace) {
      throw mapFirebaseError(error, stackTrace: stackTrace);
    }
  }

  // ── _resolveProfile ───────────────────────────────────────────────────────
  /// Resolves the active profile: role from custom claims, falling back
  /// to the `users/{uid}` document.
  ///
  /// **Bootstrap write**: if no document exists yet, creates a minimal stub
  /// with `SetOptions(merge: true)` so the rest of the app always has a
  /// readable document.
  Future<AuthenticatedUser> _resolveProfile(User user) async {
    String? departmentId;
    String? displayName = user.displayName;

    // 1. Try custom claims first.
    final idToken    = await user.getIdTokenResult();
    final claimRole  = idToken.claims?['role'];
    final claimResolved = claimRole is String && claimRole.isNotEmpty
        ? UserRole.fromClaim(claimRole)
        : null;

    UserRole role;

    try {
      final docRef = _firestore.collection('users').doc(user.uid);
      final doc    = await docRef.get();

      if (doc.exists) {
        // 2a. Document exists: read role + profile fields.
        final data = doc.data()!;
        role         = claimResolved ?? UserRole.fromClaim(data['role'] as String?);
        departmentId = data['departmentId'] as String?;
        displayName  = (data['displayName'] as String?) ?? displayName;
      } else {
        // 2b. No document: bootstrap write.
        role = claimResolved ?? UserRole.employee;
        final resolvedName =
            (displayName != null && displayName.isNotEmpty)
                ? displayName
                : (user.email ?? '').split('@').first;
        displayName = resolvedName;

        await docRef.set(
          <String, dynamic>{
            'email':       user.email ?? '',
            'displayName': resolvedName,
            'role':        role.claimName,
            'createdAt':   FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );

        log(
          'users doc created during bootstrap (Cloud Function was absent)',
          level: LogLevel.info,
          context: {'uid': user.uid},
        );
      }
    } catch (error, stackTrace) {
      // FIX: previously this re-threw a mapped failure which propagated up
      // through asyncMap and poisoned the stream permanently.
      // Now we log the error and fall back to the minimum viable profile so
      // the user is not locked out due to a transient Firestore glitch.
      log(
        'users doc read/write failed during bootstrap — using fallback profile',
        level: LogLevel.warning,
        context: {
          'uid':   user.uid,
          'error': error.toString(),
          'stack': stackTrace.toString(),
        },
      );
      // Keep whatever role we resolved from claims; default to employee.
      role        = claimResolved ?? UserRole.employee;
      displayName = displayName ?? (user.email ?? '').split('@').first;
    }

    return AuthenticatedUser(
      uid:          user.uid,
      email:        user.email ?? '',
      displayName:  displayName,
      role:         role,
      departmentId: departmentId,
    );
  }
}
