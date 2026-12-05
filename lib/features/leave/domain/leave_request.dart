/// Leave request lifecycle.
enum LeaveStatus { pending, approved, rejected, cancelled }

/// Supported leave categories.
enum LeaveType { annual, sick, maternity, paternity, unpaid }

/// Pure [LeaveRequest] domain entity.
class LeaveRequest {
  const LeaveRequest({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.type,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.requestedAt,
    this.reason,
    this.reviewedBy,
    this.reviewedAt,
  });

  final String id;
  final String employeeId;
  final String employeeName;
  final LeaveType type;
  final DateTime startDate;
  final DateTime endDate;
  final LeaveStatus status;
  final DateTime requestedAt;
  final String? reason;

  /// Manager / HR user that reviewed the request.
  final String? reviewedBy;
  final DateTime? reviewedAt;

  int get workingDays =>
      endDate.difference(startDate).inDays + 1;

  bool get isPending => status == LeaveStatus.pending;
  bool get isReviewed =>
      status == LeaveStatus.approved || status == LeaveStatus.rejected;

  LeaveRequest copyWith({
    String? id,
    String? employeeId,
    String? employeeName,
    LeaveType? type,
    DateTime? startDate,
    DateTime? endDate,
    LeaveStatus? status,
    DateTime? requestedAt,
    String? reason,
    String? reviewedBy,
    DateTime? reviewedAt,
  }) {
    return LeaveRequest(
      id: id ?? this.id,
      employeeId: employeeId ?? this.employeeId,
      employeeName: employeeName ?? this.employeeName,
      type: type ?? this.type,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      status: status ?? this.status,
      requestedAt: requestedAt ?? this.requestedAt,
      reason: reason ?? this.reason,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      reviewedAt: reviewedAt ?? this.reviewedAt,
    );
  }
}

/// Remaining balance for one leave type of one employee.
class LeaveBalance {
  const LeaveBalance({
    required this.employeeId,
    required this.type,
    required this.totalDays,
    required this.usedDays,
  });

  final String employeeId;
  final LeaveType type;
  final int totalDays;
  final int usedDays;

  int get remainingDays => totalDays - usedDays;
}
