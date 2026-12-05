/// Pure [AttendanceRecord] domain entity (one day, one employee).
class AttendanceRecord {
  const AttendanceRecord({
    required this.id,
    required this.employeeId,
    required this.date,
    this.clockIn,
    this.clockOut,
    this.note,
  });

  /// Document ID: `{employeeId}_{yyyy-MM-dd}` makes one record per
  /// employee per day, guarding against duplicates.
  final String id;
  final String employeeId;

  /// The calendar day (local midnight) this record belongs to.
  final DateTime date;

  final DateTime? clockIn;
  final DateTime? clockOut;
  final String? note;

  bool get isClockedIn => clockIn != null && clockOut == null;

  AttendanceRecord copyWith({
    String? id,
    String? employeeId,
    DateTime? date,
    DateTime? clockIn,
    DateTime? clockOut,
    String? note,
  }) {
    return AttendanceRecord(
      id: id ?? this.id,
      employeeId: employeeId ?? this.employeeId,
      date: date ?? this.date,
      clockIn: clockIn ?? this.clockIn,
      clockOut: clockOut ?? this.clockOut,
      note: note ?? this.note,
    );
  }
}
