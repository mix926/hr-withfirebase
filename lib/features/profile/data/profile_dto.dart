import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/user_profile.dart';

/// Firestore DTO for the `users/{uid}` document.
///
/// Reads whatever fields exist and tolerates missing optional ones
/// so the app works for documents created before this feature shipped.
class ProfileDto {
  const ProfileDto({
    required this.uid,
    required this.email,
    required this.displayName,
    this.phone,
    this.bio,
    this.photoUrl,
    this.jobTitle,
    this.department,
    this.location,
  });

  factory ProfileDto.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return ProfileDto(
      uid: doc.id,
      email: (data['email'] as String?) ?? '',
      displayName: (data['displayName'] as String?) ?? '',
      phone: data['phone'] as String?,
      bio: data['bio'] as String?,
      photoUrl: data['photoUrl'] as String?,
      jobTitle: data['jobTitle'] as String?,
      department: data['department'] as String?,
      location: data['location'] as String?,
    );
  }

  final String uid;
  final String email;
  final String displayName;
  final String? phone;
  final String? bio;
  final String? photoUrl;
  final String? jobTitle;
  final String? department;
  final String? location;

  UserProfile toDomain() {
    return UserProfile(
      uid: uid,
      email: email,
      displayName: displayName,
      phone: phone,
      bio: bio,
      photoUrl: photoUrl,
      jobTitle: jobTitle,
      department: department,
      location: location,
    );
  }
}
