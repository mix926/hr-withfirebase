import 'leave_request.dart';

/// Leave repository contract.
///
/// Approval transitions must be atomic: the request status and the
/// employee's remaining balance change together or not at all.
abstract class LeaveRepository {
  /// Realtime queue of pending requests.
  Stream<List<LeaveRequest>> watchPending();

  /// Realtime history for one employee.
  Stream<List<LeaveRequest>> watchEmployeeRequests(String employeeId);

  /// Writes a new (validated) leave request document.
  Future<LeaveRequest> submit(LeaveRequest request);

  /// Atomically transitions a pending request to [newStatus] and, when
  /// approving, decrements the employee's remaining balance in a
  /// Firestore transaction.
  Future<void> review({
    required String requestId,
    required LeaveStatus newStatus,
    required String reviewerId,
  });

  /// Current balance of [employeeId] for [type].
  Future<LeaveBalance> balance({
    required String employeeId,
    required LeaveType type,
  });
}
