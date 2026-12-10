import 'dart:io';

import 'user_profile.dart';

/// Contract for the signed-in user's own profile operations.
///
/// The implementation is Firestore-backed but nothing in the domain or
/// presentation layers depends on that.
abstract class ProfileRepository {
  /// Real-time stream of the current user's profile.
  ///
  /// Emits `null` when the users document does not exist yet.
  Stream<UserProfile?> watchProfile(String uid);

  /// Persists [displayName], [phone], [bio] back to `users/{uid}`.
  Future<void> updateProfile({
    required String uid,
    required String displayName,
    String? phone,
    String? bio,
    String? location,
  });

  /// Uploads [file] to Storage, writes the download URL to Firestore,
  /// and returns the new URL.
  Future<String> uploadAvatar({
    required String uid,
    required File file,
  });

  /// Delegates to FirebaseAuth `updatePassword`.
  ///
  /// The caller is responsible for re-authenticating the user before
  /// calling this when the session is older than a few minutes.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });
}
