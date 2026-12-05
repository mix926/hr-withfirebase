import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/employee.dart';
import '../domain/employee_repository.dart';

/// Immutable filter state tracking the search keyword, department filter,
/// employment type, and the document pagination cursor
/// (last loaded document id) — Practice Task 2.
class EmployeeFilterState {
  const EmployeeFilterState({
    this.search = '',
    this.departmentId,
    this.employmentType,
    this.status,
    this.lastEmployeeId,
  });

  final String search;
  final String? departmentId;
  final EmploymentType? employmentType;
  final EmployeeStatus? status;

  /// Cursor of the last loaded document, used with
  /// `startAfterDocument` for the next page.
  final String? lastEmployeeId;

  bool get isDefault =>
      search.isEmpty &&
      departmentId == null &&
      employmentType == null &&
      status == null;

  /// Derives the repository query parameters (without the cursor).
  EmployeeQuery get query => EmployeeQuery(
        search: search,
        departmentId: departmentId,
        employmentType: employmentType,
        status: status,
      );

  EmployeeFilterState copyWith({
    String? search,
    String? departmentId,
    EmploymentType? employmentType,
    EmployeeStatus? status,
    String? lastEmployeeId,
  }) {
    return EmployeeFilterState(
      search: search ?? this.search,
      departmentId: departmentId ?? this.departmentId,
      employmentType: employmentType ?? this.employmentType,
      status: status ?? this.status,
      lastEmployeeId: lastEmployeeId ?? this.lastEmployeeId,
    );
  }

  /// Returns a copy with the pagination cursor cleared (used whenever a
  /// filter field changes, restarting the query from the first page).
  EmployeeFilterState clearedCursor() => EmployeeFilterState(
        search: search,
        departmentId: departmentId,
        employmentType: employmentType,
        status: status,
      );
}

/// Filter notifier exposing field updates and a full reset
/// (Practice Task 2). Synchronous, in-memory state — hence a plain
/// [Notifier], as recommended for search inputs and dropdown selections.
class EmployeeFilterController extends Notifier<EmployeeFilterState> {
  @override
  EmployeeFilterState build() => const EmployeeFilterState();

  /// Applies a mutation with the cursor cleared, so the query restarts
  /// from the first page whenever a filter field changes.
  EmployeeFilterState _update(
    EmployeeFilterState Function(EmployeeFilterState current) change,
  ) {
    final next = change(state);
    return EmployeeFilterState(
      search: next.search,
      departmentId: next.departmentId,
      employmentType: next.employmentType,
      status: next.status,
    );
  }

  void setSearch(String value) =>
      state = _update((s) => s.copyWith(search: value));

  void setDepartment(String? departmentId) =>
      state = _update((s) => EmployeeFilterState(
            search: s.search,
            departmentId: departmentId,
            employmentType: s.employmentType,
            status: s.status,
          ));

  void setEmploymentType(EmploymentType? type) =>
      state = _update((s) => EmployeeFilterState(
            search: s.search,
            departmentId: s.departmentId,
            employmentType: type,
            status: s.status,
          ));

  void setStatus(EmployeeStatus? status) =>
      state = _update((s) => EmployeeFilterState(
            search: s.search,
            departmentId: s.departmentId,
            employmentType: s.employmentType,
            status: status,
          ));

  /// Moves the cursor to the last loaded document so the next page query
  /// starts after it.
  void advanceCursor(String? lastEmployeeId) {
    if (lastEmployeeId != null && lastEmployeeId != state.lastEmployeeId) {
      state = state.copyWith(lastEmployeeId: lastEmployeeId);
    }
  }

  /// Resets every search constraint and the cursor.
  void reset() => state = const EmployeeFilterState();
}

final employeeFilterProvider =
    NotifierProvider<EmployeeFilterController, EmployeeFilterState>(
  EmployeeFilterController.new,
);
