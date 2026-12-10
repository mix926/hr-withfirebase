/// Editable fields of the signed-in user's own profile.
///
/// Distinct from [Employee]: this model owns only the data the user may
/// self-manage (display name, phone, bio, photo).  Privileged HR fields
/// (job title, department, salary) remain on the [Employee] document.
class UserProfile {
  const UserProfile({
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

  final String uid;
  final String email;
  final String displayName;
  final String? phone;
  final String? bio;
  final String? photoUrl;

  /// Read-only HR fields surfaced for display only.
  final String? jobTitle;
  final String? department;
  final String? location;

  String get initials {
    final parts = displayName.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return displayName.isNotEmpty ? displayName[0].toUpperCase() : '?';
  }

  UserProfile copyWith({
    String? displayName,
    String? phone,
    String? bio,
    String? photoUrl,
    String? jobTitle,
    String? department,
    String? location,
  }) {
    return UserProfile(
      uid: uid,
      email: email,
      displayName: displayName ?? this.displayName,
      phone: phone ?? this.phone,
      bio: bio ?? this.bio,
      photoUrl: photoUrl ?? this.photoUrl,
      jobTitle: jobTitle ?? this.jobTitle,
      department: department ?? this.department,
      location: location ?? this.location,
    );
  }
}
