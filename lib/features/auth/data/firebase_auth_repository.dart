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
  Future<AuthenticatedUser> _resolveProfile(User user) async {
    String? departmentId;
    String? displayName = user.displayName;

    final idToken = await user.getIdTokenResult();
    final claimRole = idToken.claims?['role'];
    UserRole? role = claimRole is String && claimRole.isNotEmpty
        ? UserRole.fromClaim(claimRole)
        : null;

    try {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (doc.exists) {
        final data = doc.data()!;
        // Custom claims win; the users document is the fallback source.
        role ??= UserRole.fromClaim(data['role'] as String?);
        departmentId = data['departmentId'] as String?;
        displayName = (data['displayName'] as String?) ?? displayName;
      }
    } catch (error, stackTrace) {
      log('users doc read failed during bootstrap', level: LogLevel.warning);
      throw mapFirebaseError(error, stackTrace: stackTrace);
    }

    return AuthenticatedUser(
      uid: user.uid,
      email: user.email ?? '',
      displayName: displayName,
      role: role ?? UserRole.employee,
      departmentId: departmentId,
    );
  }
}
