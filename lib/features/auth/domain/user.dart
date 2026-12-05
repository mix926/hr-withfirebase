/// Standard HR system roles, resolved from Firebase Custom Claims or the
/// Firestore user document.
enum UserRole {
  hrAdmin,
  manager,
  employee;

  /// Parses the raw claim/document string; unknown values fall back to
  /// the least privileged role.
  static UserRole fromClaim(String? raw) {
    switch (raw) {
      case 'hr_admin':
      case 'hrAdmin':
        return UserRole.hrAdmin;
      case 'manager':
        return UserRole.manager;
      default:
        return UserRole.employee;
    }
  }

  String get claimName => switch (this) {
        UserRole.hrAdmin => 'hr_admin',
        UserRole.manager => 'manager',
        UserRole.employee => 'employee',
      };

  String get label => switch (this) {
        UserRole.hrAdmin => 'HR Admin',
        UserRole.manager => 'Department Manager',
        UserRole.employee => 'Employee',
      };
}

/// Framework-free authenticated session user.
///
/// Holds identity plus the resolved authorization context (role and, for
/// managers, the department they oversee).
class AuthenticatedUser {
  const AuthenticatedUser({
    required this.uid,
    required this.email,
    required this.role,
    this.displayName,
    this.departmentId,
  });

  final String uid;
  final String email;
  final String? displayName;

  /// Resolved role, backed by Firestore user claims.
  final UserRole role;

  /// Department the employee belongs to / manages.
  final String? departmentId;

  bool get isSignedIn => uid.isNotEmpty;
}
