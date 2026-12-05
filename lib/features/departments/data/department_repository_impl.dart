import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/failure.dart';
import '../domain/department.dart';

/// Firestore-backed [DepartmentRepository].
///
/// All reads and writes are wrapped in [_guard] so Firebase errors are
/// translated to typed domain [Failure]s before reaching the
/// presentation layer.
class FirebaseDepartmentRepository implements DepartmentRepository {
  FirebaseDepartmentRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _departments =>
      _firestore.collection('departments');

  Department _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return Department(
      id: doc.id,
      name: (data['name'] as String?) ?? '',
      description: data['description'] as String?,
      headCount: (data['headCount'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> _toMap(Department dept) => <String, dynamic>{
        'name': dept.name,
        'description': dept.description,
        'headCount': dept.headCount,
      };

  @override
  Stream<List<Department>> watchAll() {
    return _departments
        .orderBy('name')
        .snapshots()
        .map((snap) => snap.docs.map(_fromDoc).toList())
        .handleError((Object error, StackTrace stackTrace) {
      throw mapFirebaseError(error, stackTrace: stackTrace);
    });
  }

  @override
  Future<void> upsert(Department department) {
    return _guard(() async {
      await _departments
          .doc(department.id.isEmpty ? null : department.id)
          .set(_toMap(department), SetOptions(merge: true));
    });
  }

  @override
  Future<void> delete(String id) {
    return _guard(() async {
      await _departments.doc(id).delete();
    });
  }

  Future<T> _guard<T>(Future<T> Function() action) {
    return action().catchError((Object error, StackTrace stackTrace) {
      throw mapFirebaseError(error, stackTrace: stackTrace);
    });
  }
}
