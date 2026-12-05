import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase_providers.dart';
import '../data/department_repository_impl.dart';
import '../domain/department.dart';

/// Dependency-injected department repository.
final departmentRepositoryProvider = Provider<FirebaseDepartmentRepository>(
  (ref) => FirebaseDepartmentRepository(ref.watch(firestoreProvider)),
);

/// Realtime stream of all departments, ordered by name.
final departmentsStreamProvider = StreamProvider<List<Department>>((ref) {
  return ref.watch(departmentRepositoryProvider).watchAll();
});

/// Handles department create/update and delete mutations.
class DepartmentsController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  /// Creates a new department or updates an existing one.
  Future<bool> upsert(Department department) {
    return _run(
      () => ref.read(departmentRepositoryProvider).upsert(department),
    );
  }

  /// Permanently removes a department.
  Future<bool> delete(String id) {
    return _run(
      () => ref.read(departmentRepositoryProvider).delete(id),
    );
  }

  Future<bool> _run(Future<void> Function() action) {
    return action().then((_) {
      if (ref.mounted) state = const AsyncData<void>(null);
      return true;
    }).catchError((Object error, StackTrace stackTrace) {
      if (ref.mounted) state = AsyncError(error, stackTrace);
      return false;
    });
  }
}

final departmentsControllerProvider =
    AsyncNotifierProvider<DepartmentsController, void>(
  DepartmentsController.new,
);
