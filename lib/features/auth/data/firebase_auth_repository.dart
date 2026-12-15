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

  @override
  Stream<AuthenticatedUser?> watchSession() {
    return _auth.authStateChanges().asyncMap((user) async {
      if (user == null) return null;
      try {
        return await _resolveProfile(user);
      } catch (error, stackTrace) {
        log('session bootstrap failed',
            level: LogLevel.error, context: {'uid': user.uid});
        // Surface the mapped failure downstream while keeping the user
        // technically signed in for retry logic.
        throw mapFirebaseError(error, stackTrace: stackTrace);
      }
    });
  }

  @override
  Future<AuthenticatedUser> signIn({
    required String email,
    required String password,
  }) {
    try {
      return _auth
          .signInWithEmailAndPassword(email: email, password: password)
          .then((cred) => _resolveProfile(cred.user!));
    } catch (error, stackTrace) {
      throw mapFirebaseError(error, stackTrace: stackTrace);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (error, stackTrace) {
      throw mapFirebaseError(error, stackTrace: stackTrace);
    }
  }

  /// Resolves the active profile: role from custom claims, falling back
  /// to the `users/{uid}` document.
  ///
  /// **Bootstrap write**: if no document exists yet (the Cloud Function
  /// `onUserCreated` may not have run, or was skipped in development),
  /// this method creates a minimal `users/{uid}` stub with
  /// `SetOptions(merge: true)` so the rest of the app always has a
  /// readable document.  Fields written:
  ///   • `email`        — from FirebaseAuth
  ///   • `displayName`  — from FirebaseAuth display name, falls back to
  ///                      the local part of the email address
  ///   • `role`         — resolved role (claim > doc > 'employee')
  ///   • `createdAt`    — `FieldValue.serverTimestamp()` (skipped if
  ///                      already set, thanks to merge)
  ///
  /// The write is intentionally idempotent: re-signing-in never
  /// overwrites a document that the Cloud Function already populated.
  Future<AuthenticatedUser> _resolveProfile(User user) async {
    String? departmentId;
    String? displayName = user.displayName;

    // --- 1. Try to get a role from Firebase Custom Claims -------------------
    final idToken = await user.getIdTokenResult();
    final claimRole = idToken.claims?['role'];
    final claimResolved = claimRole is String && claimRole.isNotEmpty
        ? UserRole.fromClaim(claimRole)
        : null; // null means "no claim — check Firestore next"

    UserRole role;

    try {
      final docRef = _firestore.collection('users').doc(user.uid);
      final doc = await docRef.get();

      if (doc.exists) {
        // --- 2a. Document exists: read role + profile fields ---------------
        final data = doc.data()!;
        // Custom claims win; the users document is the fallback source.
        role = claimResolved ??
            UserRole.fromClaim(data['role'] as String?);
        departmentId = data['departmentId'] as String?;
        displayName = (data['displayName'] as String?) ?? displayName;
      } else {
        // --- 2b. No document: bootstrap write ------------------------------
        // No document exists (Cloud Function skipped or new dev account).
        // Derive a readable display name: Auth profile first, then the
        // local part of the email address (e.g. "john.doe" from
        // "john.doe@example.com").
        role = claimResolved ?? UserRole.employee;
        final resolvedName =
            (displayName != null && displayName.isNotEmpty)
                ? displayName
                : (user.email ?? '').split('@').first;
        displayName = resolvedName;

        await docRef.set(
          <String, dynamic>{
            'email': user.email ?? '',
            'displayName': resolvedName,
            'role': role.claimName,
            // departmentId intentionally omitted — HR assigns it later.
            'createdAt': FieldValue.serverTimestamp(),
          },
          // merge: true makes this safe to call repeatedly; it never
          // clobbers a document written by the Cloud Function.
          SetOptions(merge: true),
        );

        log(
          'users doc created during bootstrap (Cloud Function was absent)',
          level: LogLevel.info,
          context: {'uid': user.uid},
        );
      }
    } catch (error, stackTrace) {
      log('users doc read/write failed during bootstrap',
          level: LogLevel.warning);
      throw mapFirebaseError(error, stackTrace: stackTrace);
    }

    return AuthenticatedUser(
      uid: user.uid,
      email: user.email ?? '',
      displayName: displayName,
      role: role,
      departmentId: departmentId,
    );
  }
}
