import 'dart:async';
import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase_providers.dart';
import '../data/employee_repository_impl.dart';
import '../domain/employee.dart';
import '../domain/employee_repository.dart';
import 'employee_filter_controller.dart';

/// Firebase Storage singleton (mirrors the firestore/auth pattern).
final _firebaseStorageProvider = Provider<FirebaseStorage>(
  (ref) => FirebaseStorage.instance,
);

/// Dependency-injected employee repository (Practice Task 1).
final employeeRepositoryProvider = Provider<EmployeeRepository>((ref) {
  return EmployeeRepositoryImpl(ref.watch(firestoreProvider));
});

/// Simple department reference model for the filter dropdown.
class DepartmentRef {
  const DepartmentRef({required this.id, required this.name});

  final String id;
  final String name;
}

/// Realtime department list for the filter dropdown.
final departmentsProvider = StreamProvider<List<DepartmentRef>>((ref) {
  return ref
      .watch(firestoreProvider)
      .collection('departments')
      .orderBy('name')
      .snapshots()
      .map(
        (snap) => snap.docs
            .map((doc) => DepartmentRef(
                  id: doc.id,
                  name: (doc.data()['name'] as String?) ?? doc.id,
                ))
            .toList(),
      );
});

/// Renderable state of the paginated directory.
class EmployeesDirectoryState {
  const EmployeesDirectoryState({
    required this.employees,
    required this.hasMore,
    this.lastId,
    this.isLoadingMore = false,
  });

  final List<Employee> employees;
  final bool hasMore;
  final String? lastId;
  final bool isLoadingMore;
}

/// Paginated, filter-aware employee directory controller
/// (Practice Task 2).
///
/// `build` watches the active filter parameters and executes the
/// indexed Firestore query with `startAfterDocument` cursor pagination
/// for subsequent pages.
class EmployeesDirectoryController
    extends AsyncNotifier<EmployeesDirectoryState> {
  static const _pageSize = 20;

  @override
  Future<EmployeesDirectoryState> build() async {
    // Watch only the query-relevant fields (cursor changes must not
    // restart the query).
    final (search, departmentId, employmentType, status) = ref.watch(
      employeeFilterProvider.select(
        (s) => (s.search, s.departmentId, s.employmentType, s.status),
      ),
    );

    final page = await ref.read(employeeRepositoryProvider).fetchPage(
          query: EmployeeQuery(
            search: search,
            departmentId: departmentId,
            employmentType: employmentType,
            status: status,
          ),
          limit: _pageSize,
        );

    // Record the cursor on the filter state so it can be inspected or
    // reset alongside the other constraints.
    ref
        .read(employeeFilterProvider.notifier)
        .advanceCursor(page.lastId);

    return EmployeesDirectoryState(
      employees: page.items,
      hasMore: page.hasMore,
      lastId: page.lastId,
    );
  }

  /// Loads the next page starting after the last loaded document.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.isLoadingMore) {
      return;
    }

    // In-flight guard: disable duplicate loads while a page is fetching.
    state = AsyncData(
      EmployeesDirectoryState(
        employees: current.employees,
        hasMore: current.hasMore,
        lastId: current.lastId,
        isLoadingMore: true,
      ),
    );

    try {
      final filter = ref.read(employeeFilterProvider);
      final page = await ref.read(employeeRepositoryProvider).fetchPage(
            query: filter.query,
            limit: _pageSize,
            startAfterId: current.lastId,
          );

      ref
          .read(employeeFilterProvider.notifier)
          .advanceCursor(page.lastId);

      state = AsyncData(
        EmployeesDirectoryState(
          employees: [...current.employees, ...page.items],
          hasMore: page.hasMore,
          lastId: page.lastId,
        ),
      );
    } catch (error, stackTrace) {
      // Keep the loaded pages; surface the error via the async state.
      state = AsyncError(error, stackTrace);
    }
  }
}

final employeesDirectoryProvider = AsyncNotifierProvider<
    EmployeesDirectoryController, EmployeesDirectoryState>(
  EmployeesDirectoryController.new,
);

// ---------------------------------------------------------------------------
// Task 2 additions
// ---------------------------------------------------------------------------

/// Realtime single-employee subscription, keyed by document ID.
final employeeDetailProvider =
    StreamProvider.family<Employee?, String>((ref, employeeId) {
  return ref.watch(employeeRepositoryProvider).watchEmployee(employeeId);
});

/// Handles photo upload to Firebase Storage and the follow-up Firestore
/// update. Parameterised by the employee's document ID.
///
/// Riverpod 3 family notifiers: the factory function receives the arg and
/// passes it to the constructor; the notifier itself extends [AsyncNotifier]
/// with a no-arg [build].
class PhotoUploadController extends AsyncNotifier<void> {
  PhotoUploadController(this._employeeId);

  final String _employeeId;

  @override
  FutureOr<void> build() {}

  /// Uploads [file] to `employees/{_employeeId}/avatar.jpg`, then writes
  /// the resulting download URL back to the employee document.
  Future<bool> upload(File file) {
    return _run(() async {
      final storage = ref.read(_firebaseStorageProvider);
      final storageRef =
          storage.ref().child('employees/$_employeeId/avatar.jpg');

      await storageRef.putFile(
        file,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      final url = await storageRef.getDownloadURL();

      // Fetch current employee, patch photoUrl, write back.
      final repo = ref.read(employeeRepositoryProvider);
      final existing = await repo.findById(_employeeId);
      if (existing == null) return;
      await repo.upsert(existing.copyWith(photoUrl: url));
    });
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

final photoUploadControllerProvider =
    AsyncNotifierProvider.family<PhotoUploadController, void, String>(
  (employeeId) => PhotoUploadController(employeeId),
);
