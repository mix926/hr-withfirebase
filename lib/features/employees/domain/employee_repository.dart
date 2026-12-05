import 'employee.dart';

/// Query parameters for the employee directory.
class EmployeeQuery {
  const EmployeeQuery({
    this.search = '',
    this.departmentId,
    this.employmentType,
    this.status,
  });

  /// Free-text search keyword (matched against a lowercased name key).
  final String search;

  /// Department filter; `null` means all departments.
  final String? departmentId;

  /// Employment type filter; `null` means all types.
  final EmploymentType? employmentType;

  /// Status filter; `null` means all statuses.
  final EmployeeStatus? status;

  EmployeeQuery copyWith({
    String? search,
    String? departmentId,
    EmploymentType? employmentType,
    EmployeeStatus? status,
  }) {
    return EmployeeQuery(
      search: search ?? this.search,
      departmentId: departmentId ?? this.departmentId,
      employmentType: employmentType ?? this.employmentType,
      status: status ?? this.status,
    );
  }
}

/// One page of a cursor-paginated employee query.
class EmployeePage {
  const EmployeePage({
    required this.items,
    required this.hasMore,
    this.lastId,
  });

  final List<Employee> items;

  /// Document ID of the last item; used as the pagination cursor for the
  /// next `startAfterDocument` call.
  final String? lastId;

  /// Whether more documents likely follow.
  final bool hasMore;
}

/// Employee repository contract (Practice Task 1).
///
/// Implementations must run indexed Firestore queries, apply cursor
/// pagination via `startAfterDocument`, map Firebase errors to domain
/// failures, and return domain models only.
abstract class EmployeeRepository {
  /// Fetches a single page of the directory matching [query], starting
  /// after the document with id [startAfterId] when provided.
  Future<EmployeePage> fetchPage({
    required EmployeeQuery query,
    int limit = 20,
    String? startAfterId,
  });

  /// Looks up a single employee by document ID.
  Future<Employee?> findById(String id);

  /// Realtime subscription to a single employee document.
  Stream<Employee?> watchEmployee(String id);

  /// Realtime subscription to the whole (small) directory, used by
  /// dashboards and approval flows.
  Stream<List<Employee>> watchAll();

  /// Creates or updates an employee document.
  Future<void> upsert(Employee employee);
}
