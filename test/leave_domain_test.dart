import 'package:flutter_test/flutter_test.dart';

import 'package:hr_withfirebase/features/leave/domain/leave_request.dart';

void main() {
  group('LeaveRequest', () {
    test('workingDays is inclusive of both endpoints', () {
      final request = _request(
        start: DateTime(2026, 3, 2),
        end: DateTime(2026, 3, 6),
      );
      expect(request.workingDays, 5);
    });

    test('same-day request counts as one working day', () {
      final request = _request(
        start: DateTime(2026, 3, 2),
        end: DateTime(2026, 3, 2),
      );
      expect(request.workingDays, 1);
    });

    test('isPending / isReviewed reflect the lifecycle', () {
      final pending = _request();
      expect(pending.isPending, isTrue);
      expect(pending.isReviewed, isFalse);

      final approved = pending.copyWith(status: LeaveStatus.approved);
      expect(approved.isPending, isFalse);
      expect(approved.isReviewed, isTrue);

      final rejected = pending.copyWith(status: LeaveStatus.rejected);
      expect(rejected.isReviewed, isTrue);

      final cancelled = pending.copyWith(status: LeaveStatus.cancelled);
      expect(cancelled.isReviewed, isFalse);
    });

    test('copyWith preserves unspecified fields', () {
      final base = _request(reason: 'family event');
      final updated = base.copyWith(status: LeaveStatus.approved, reviewedBy: 'm1');
      expect(updated.reason, 'family event');
      expect(updated.startDate, base.startDate);
      expect(updated.reviewedBy, 'm1');
    });
  });

  group('LeaveBalance', () {
    test('remainingDays is total minus used', () {
      const balance = LeaveBalance(
        employeeId: 'e1',
        type: LeaveType.annual,
        totalDays: 20,
        usedDays: 7,
      );
      expect(balance.remainingDays, 13);
    });

    test('remainingDays can reach but not drop below zero only by input', () {
      const overdrawn = LeaveBalance(
        employeeId: 'e1',
        type: LeaveType.sick,
        totalDays: 10,
        usedDays: 10,
      );
      expect(overdrawn.remainingDays, 0);
    });
  });
}

LeaveRequest _request({
  DateTime? start,
  DateTime? end,
  LeaveStatus status = LeaveStatus.pending,
  String? reason,
}) {
  return LeaveRequest(
    id: 'req1',
    employeeId: 'e1',
    employeeName: 'Test Employee',
    type: LeaveType.annual,
    startDate: start ?? DateTime(2026, 3, 2),
    endDate: end ?? DateTime(2026, 3, 6),
    status: status,
    requestedAt: DateTime(2026, 3, 1),
    reason: reason,
  );
}
