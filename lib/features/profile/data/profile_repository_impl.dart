import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../../../core/errors/failure.dart';
import '../domain/profile_repository.dart';
import '../domain/user_profile.dart';
import 'profile_dto.dart';

/// Firestore + Firebase Auth backed [ProfileRepository].
///
/// Users document path:  `users/{uid}`
/// Avatar storage path:  `avatars/{uid}/avatar.jpg`
class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl(this._firestore, this._auth, this._storage);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final FirebaseStorage _storage;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _firestore.collection('users').doc(uid);

  @override
  Stream<UserProfile?> watchProfile(String uid) {
    return _doc(uid).snapshots().map((snap) {
      if (!snap.exists) return null;
      return ProfileDto.fromFirestore(snap).toDomain();
    }).handleError((Object error, StackTrace stackTrace) {
      throw mapFirebaseError(error, stackTrace: stackTrace);
    });
  }

  @override
  Future<void> updateProfile({
    required String uid,
    required String displayName,
    String? phone,
    String? bio,
    String? location,
  }) {
    return _guard(() async {
      final updates = <String, dynamic>{
        'displayName': displayName.trim(),
        if (phone != null) 'phone': phone.trim(),
        if (bio != null) 'bio': bio.trim(),
        if (location != null) 'location': location.trim(),
      };
      await _doc(uid).set(updates, SetOptions(merge: true));

      // Keep FirebaseAuth display name in sync.
      final user = _auth.currentUser;
      if (user != null) {
        await user.updateDisplayName(displayName.trim());
      }
    });
  }

  @override
  Future<String> uploadAvatar({
    required String uid,
    required File file,
  }) {
    return _guard(() async {
      final ref = _storage.ref().child('avatars/$uid/avatar.jpg');
      await ref.putFile(
        file,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      final url = await ref.getDownloadURL();
      await _doc(uid).set({'photoUrl': url}, SetOptions(merge: true));
      return url;
    });
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return _guard(() async {
      final user = _auth.currentUser;
      if (user == null || user.email == null) {
        throw UnauthenticatedFailure('no-current-user');
      }

      // Re-authenticate to satisfy Firebase's recent-login requirement.
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
    });
  }

  Future<T> _guard<T>(Future<T> Function() action) {
    return action().catchError((Object error, StackTrace stackTrace) {
      throw mapFirebaseError(error, stackTrace: stackTrace);
    });
  }
}
