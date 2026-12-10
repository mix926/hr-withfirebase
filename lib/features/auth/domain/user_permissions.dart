import 'user.dart';

/// Ergonomic permission checks used to gate UI controls.
///
/// Practice Task 3: a Dart extension on the authenticated user entity
/// providing boolean permission evaluation for operational capabilities
/// such as approving leave requests or updating employee profiles.
extension UserRolePermissions on AuthenticatedUser {
  /// Can approve or reject pending leave requests.
  bool get canApproveLeave =>
      role == UserRole.hrAdmin || role == UserRole.manager;

  /// Can create, edit and deactivate employee profiles.
  bool get canEditEmployeeProfiles => role == UserRole.hrAdmin;

  /// Can browse the full employee directory and department list.
  bool get canViewFullDirectory =>
      role == UserRole.hrAdmin || role == UserRole.manager;

  /// Can view shift schedule.
  bool get canViewShifts =>
      role == UserRole.hrAdmin || role == UserRole.manager;

  /// Can view departments list.
  bool get canViewDepartments =>
      role == UserRole.hrAdmin || role == UserRole.manager;

  /// Can view compensation / salary data.
  bool get canViewCompensation => role == UserRole.hrAdmin;

  /// Can read audit logs of sensitive changes.
  bool get canViewAuditLogs => role == UserRole.hrAdmin;

  /// Can view the HR dashboard with org-wide stats.
  bool get canViewDashboard => role == UserRole.hrAdmin;

  /// Scopes the leave request queue this user may review. `null` means
  /// every department (HR Admin); otherwise only their own department.
  String? get reviewableDepartmentId =>
      role == UserRole.hrAdmin ? null : departmentId;
}
