import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/failure.dart';
import '../domain/employee.dart';
import '../domain/employee_repository.dart';
import 'employee_dto.dart';

/// Firestore-backed [EmployeeRepository] (Practice Task 1).
///
/// - Uses `withConverter` + [EmployeeDto] for type-safe reads/writes.
/// - Builds indexed `where`/`orderBy` queries from [EmployeeQuery].
/// - Paginates with `startAfterDocument` cursors.
/// - Maps every backend error to a domain [Failure].
class EmployeeRepositoryImpl implements EmployeeRepository {
  EmployeeRepositoryImpl(this._firestore);

  final FirebaseFirestore _firestore;

  static const _pageSizeDefault = 20;

  CollectionReference<EmployeeDto> get _employees =>
      _firestore
          .collection('employees')
          .withConverter<EmployeeDto>(
            fromFirestore: EmployeeConverter.fromFirestore,
            toFirestore: EmployeeConverter.toFirestore,
          );

  @override
  Future<EmployeePage> fetchPage({
    required EmployeeQuery query,
    int limit = _pageSizeDefault,
    String? startAfterId,
  }) {
    return _guard(() async {
      Query<EmployeeDto> q = _employees;

      if (query.departmentId != null) {
        q = q.where('departmentId', isEqualTo: query.departmentId);
      }
      if (query.employmentType != null) {
        q = q.where(
          'employmentType',
          isEqualTo: query.employmentType!.name,
        );
      }
      if (query.status != null) {
        q = q.where('status', isEqualTo: query.status!.name);
      }

      final search = query.search.trim().toLowerCase();
      if (search.isNotEmpty) {
        // Indexed prefix search on the lowercased name key.
        q = q
            .where('searchKey',
                isGreaterThanOrEqualTo: search,
                isLessThan: '$search\uf8ff')
            .orderBy('searchKey');
      } else {
        q = q.orderBy('searchKey');
      }

      // Cursor: resolve the previous page's last document into a
      // DocumentSnapshot, then start after it.
      if (startAfterId != null) {
        final snapshot = await _firestore
            .collection('employees')
            .doc(startAfterId)
            .get();
        q = q.startAfterDocument(snapshot);
      }

      final snap = await q.limit(limit).get();
      final employees =
          snap.docs.map((doc) => doc.data().toDomain()).toList(growable: false);

      return EmployeePage(
        items: employees,
        lastId: snap.docs.isEmpty ? null : snap.docs.last.id,
        // If the page was full, more documents probably follow.
        hasMore: snap.docs.length >= limit,
      );
    });
  }

  @override
  Future<Employee?> findById(String id) {
    return _guard(() async {
      final doc = await _employees.doc(id).get();
      return doc.exists ? doc.data()!.toDomain() : null;
    });
  }

  @override
  Stream<Employee?> watchEmployee(String id) {
    return _employees
        .doc(id)
        .snapshots()
        .map((doc) => doc.exists ? doc.data()!.toDomain() : null);
  }

  @override
  Stream<List<Employee>> watchAll() {
    return _employees
        .orderBy('searchKey')
        .snapshots()
        .map((snap) =>
            snap.docs.map((doc) => doc.data().toDomain()).toList());
  }

  @override
  Future<void> upsert(Employee employee) {
    return _guard(() async {
      final dto = EmployeeDto.fromDomain(employee);
      await _employees.doc(employee.id).set(dto);
    });
  }

  /// Centralized Firebase error interception for every operation.
  Future<T> _guard<T>(Future<T> Function() action) {
    return action().catchError((Object error, StackTrace stackTrace) {
      throw mapFirebaseError(error, stackTrace: stackTrace);
    });
  }
}
