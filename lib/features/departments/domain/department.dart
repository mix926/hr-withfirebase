/// Pure domain model for an organisational department.
///
/// No Flutter or Firebase imports — domain layer is framework-free.
class Department {
  const Department({
    required this.id,
    required this.name,
    this.description,
    this.headCount = 0,
  });

  /// Firestore document ID.
  final String id;
  final String name;
  final String? description;

  /// Number of employees currently assigned to this department.
  final int headCount;

  Department copyWith({
    String? id,
    String? name,
    String? description,
    int? headCount,
  }) =>
      Department(
        id: id ?? this.id,
        name: name ?? this.name,
        description: description ?? this.description,
        headCount: headCount ?? this.headCount,
      );
}

/// Abstract repository contract — no Firebase imports.
abstract class DepartmentRepository {
  /// Realtime stream of all departments ordered by name.
  Stream<List<Department>> watchAll();

  /// Creates or updates a department document (merge).
  Future<void> upsert(Department department);

  /// Permanently removes a department document.
  Future<void> delete(String id);
}
