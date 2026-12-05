import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/employee.dart';

/// Firestore DTO for the `employees` collection (Practice Task 1).
///
/// Handles [Timestamp] conversion for `hireDate`, document IDs, and
/// provides `toMap` / `fromFirestore` used by `withConverter`.
class EmployeeDto {
  const EmployeeDto({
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
    required this.searchKey,
  });

  factory EmployeeDto.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return EmployeeDto(
      id: doc.id,
      firstName: (data['firstName'] as String?) ?? '',
      lastName: (data['lastName'] as String?) ?? '',
      email: (data['email'] as String?) ?? '',
      jobTitle: (data['jobTitle'] as String?) ?? '',
      departmentId: (data['departmentId'] as String?) ?? '',
      employmentType: _parseType(data['employmentType']),
      status: _parseStatus(data['status']),
      hireDate: (data['hireDate'] as Timestamp?)?.toDate() ??
          DateTime.fromMillisecondsSinceEpoch(0),
      managerId: data['managerId'] as String?,
      photoUrl: data['photoUrl'] as String?,
      searchKey: (data['searchKey'] as String?) ?? '',
    );
  }

  static EmploymentType _parseType(Object? raw) {
    return EmploymentType.values.asNameMap()[raw as String?] ??
        EmploymentType.fullTime;
  }

  static EmployeeStatus _parseStatus(Object? raw) {
    return EmployeeStatus.values.asNameMap()[raw as String?] ??
        EmployeeStatus.active;
  }

  final String id;
  final String firstName;
  final String lastName;
  final String email;
  final String jobTitle;
  final String departmentId;
  final EmploymentType employmentType;
  final EmployeeStatus status;
  final DateTime hireDate;
  final String? managerId;
  final String? photoUrl;

  /// Lowercased `last-first` key used for prefix search queries.
  final String searchKey;

  /// Serializes to a Firestore-compatible map. `searchKey` is derived so
  /// prefix queries stay consistent.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'firstName': firstName,
      'lastName': lastName,
      'email': email,
      'jobTitle': jobTitle,
      'departmentId': departmentId,
      'employmentType': employmentType.name,
      'status': status.name,
      'hireDate': Timestamp.fromDate(hireDate),
      'managerId': managerId,
      'photoUrl': photoUrl,
      'searchKey': searchKey,
    };
  }

  /// Domain mapper: translates the Firestore DTO into the clean,
  /// immutable domain model without leaking Firebase dependencies into
  /// the domain layer.
  Employee toDomain() {
    return Employee(
      id: id,
      firstName: firstName,
      lastName: lastName,
      email: email,
      jobTitle: jobTitle,
      departmentId: departmentId,
      employmentType: employmentType,
      status: status,
      hireDate: hireDate,
      managerId: managerId,
      photoUrl: photoUrl,
    );
  }

  /// Builds a DTO from a domain model (used on writes).
  factory EmployeeDto.fromDomain(Employee employee) {
    return EmployeeDto(
      id: employee.id,
      firstName: employee.firstName,
      lastName: employee.lastName,
      email: employee.email,
      jobTitle: employee.jobTitle,
      departmentId: employee.departmentId,
      employmentType: employee.employmentType,
      status: employee.status,
      hireDate: employee.hireDate,
      managerId: employee.managerId,
      photoUrl: employee.photoUrl,
      searchKey:
          '${employee.lastName.toLowerCase()} ${employee.firstName.toLowerCase()}'
              .trim(),
    );
  }
}

/// Type-safe converters bound via `collection.withConverter`.
class EmployeeConverter {
  const EmployeeConverter._();

  static EmployeeDto fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
    SnapshotOptions? options,
  ) =>
      EmployeeDto.fromFirestore(snapshot);

  static Map<String, dynamic> toFirestore(
    EmployeeDto value,
    SetOptions? options,
  ) =>
      value.toMap();
}
