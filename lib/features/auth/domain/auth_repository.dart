import '../domain/user.dart';

/// Auth feature repository contract.
///
/// Session bootstrapping listens to the FirebaseAuth
/// `authStateChanges()` stream; when authenticated, the implementation
/// resolves the user's role from the Firestore `users/{uid}` document or
/// Firebase Custom Claims to establish the active profile.
abstract class AuthRepository {
  /// Continuous session stream; emits `null` when signed out.
  Stream<AuthenticatedUser?> watchSession();

  /// Signs in with email + password and returns the resolved profile.
  Future<AuthenticatedUser> signIn({
    required String email,
    required String password,
  });

  /// Signs out of the current session.
  Future<void> signOut();
}
