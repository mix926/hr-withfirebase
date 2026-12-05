import 'attendance_record.dart';

/// Attendance repository contract.
abstract class AttendanceRepository {
  /// Realtime stream of today's records, ordered by clock-in time.
  Stream<List<AttendanceRecord>> watchToday();

  /// Realtime stream of one employee's history.
  Stream<List<AttendanceRecord>> watchEmployeeHistory(String employeeId);

  /// Creates today's record with a server-side clock-in timestamp.
  /// Throws a validation failure if already clocked in.
  Future<void> clockIn({
    required String employeeId,
    String? note,
  });

  /// Completes today's record with a server-side clock-out timestamp.
  /// Throws a validation failure if not clocked in.
  Future<void> clockOut({required String employeeId});
}
