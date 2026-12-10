import 'dart:async';
import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/profile_repository_impl.dart';
import '../domain/profile_repository.dart';
import '../domain/user_profile.dart';

// ---------------------------------------------------------------------------
// Repository DI
// ---------------------------------------------------------------------------

final _firebaseStorageProvider = Provider<FirebaseStorage>(
  (ref) => FirebaseStorage.instance,
);

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepositoryImpl(
    ref.watch(firestoreProvider),
    ref.watch(firebaseAuthProvider),
    ref.watch(_firebaseStorageProvider),
  );
});

// ---------------------------------------------------------------------------
// Real-time profile stream
// ---------------------------------------------------------------------------

/// Streams the signed-in user's own profile document.
///
/// Returns `null` while signed out or if the document doesn't exist yet.
final profileProvider = StreamProvider<UserProfile?>((ref) {
  final uid = ref.watch(currentUserProvider)?.uid;
  if (uid == null) return Stream.value(null);
  return ref.watch(profileRepositoryProvider).watchProfile(uid);
});

// ---------------------------------------------------------------------------
// Update profile controller
// ---------------------------------------------------------------------------

class UpdateProfileController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  /// Saves edited name / phone / bio / location fields.
  Future<void> save({
    required String displayName,
    String? phone,
    String? bio,
    String? location,
  }) {
    return _run(() async {
      final uid = ref.read(currentUserProvider)?.uid;
      if (uid == null) return;

      await ref.read(profileRepositoryProvider).updateProfile(
            uid: uid,
            displayName: displayName,
            phone: phone,
            bio: bio,
            location: location,
          );
    });
  }

  /// Uploads [file] to Storage and writes the new URL back to Firestore.
  Future<void> uploadAvatar(File file) {
    return _run(() async {
      final uid = ref.read(currentUserProvider)?.uid;
      if (uid == null) return;

      await ref.read(profileRepositoryProvider).uploadAvatar(
            uid: uid,
            file: file,
          );
    });
  }

  Future<void> _run(Future<void> Function() action) {
    state = const AsyncLoading();
    final future = action();
    return future.then((_) {
      if (ref.mounted) state = const AsyncData<void>(null);
    }).catchError((Object error, StackTrace stackTrace) {
      if (ref.mounted) state = AsyncError(error, stackTrace);
      throw error;
    });
  }
}

final updateProfileControllerProvider =
    AsyncNotifierProvider<UpdateProfileController, void>(
  UpdateProfileController.new,
);

// ---------------------------------------------------------------------------
// Change password controller
// ---------------------------------------------------------------------------

class ChangePasswordController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    state = const AsyncLoading();
    final future = ref.read(profileRepositoryProvider).changePassword(
          currentPassword: currentPassword,
          newPassword: newPassword,
        );
    return future.then((_) {
      if (ref.mounted) state = const AsyncData<void>(null);
    }).catchError((Object error, StackTrace stackTrace) {
      if (ref.mounted) state = AsyncError(error, stackTrace);
      throw error;
    });
  }
}

final changePasswordControllerProvider =
    AsyncNotifierProvider<ChangePasswordController, void>(
  ChangePasswordController.new,
);
