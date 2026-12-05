/// Employment type of the record.
enum EmploymentType { fullTime, partTime, contract, probation }

/// Lifecycle status of the employee record.
enum EmployeeStatus { active, onLeave, terminated }

/// Pure, framework-free Employee domain model (PIM).
class Employee {
  const Employee({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.jobTitle,
    required this.departmentId,
    required this.employmentType,
    required this.status,
    required this.hireDate,
    this.managerId,
    this.photoUrl,
  });

  /// Firestore document ID.
  final String id;
  final String firstName;
  final String lastName;
  final String email;
  final String jobTitle;
  final String departmentId;
  final EmploymentType employmentType;
  final EmployeeStatus status;
  final DateTime hireDate;

  /// Reporting manager (employee document ID).
  final String? managerId;
  final String? photoUrl;

  String get fullName => '$firstName $lastName';

  bool get isActive => status == EmployeeStatus.active;

  Employee copyWith({
    String? id,
    String? firstName,
    String? lastName,
    String? email,
    String? jobTitle,
    String? departmentId,
    EmploymentType? employmentType,
    EmployeeStatus? status,
    DateTime? hireDate,
    String? managerId,
    String? photoUrl,
  }) {
    return Employee(
      id: id ?? this.id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      email: email ?? this.email,
      jobTitle: jobTitle ?? this.jobTitle,
      departmentId: departmentId ?? this.departmentId,
      employmentType: employmentType ?? this.employmentType,
      status: status ?? this.status,
      hireDate: hireDate ?? this.hireDate,
      managerId: managerId ?? this.managerId,
      photoUrl: photoUrl ?? this.photoUrl,
    );
  }
}
