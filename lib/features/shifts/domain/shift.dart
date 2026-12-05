import 'package:flutter/material.dart';

/// The broad category of a shift, used for colour-coding and filtering.
enum ShiftType { morning, afternoon, night, flexible }

/// A reusable shift definition (e.g. "Morning A", 06:00–14:00).
///
/// [TimeOfDay] values are stored in Firestore as `'HH:mm'` strings via
/// [ShiftDto] in the data layer; the domain entity carries Flutter's
/// [TimeOfDay] so it integrates cleanly with time pickers.
class Shift {
  const Shift({
    required this.id,
    required this.name,
    required this.type,
    required this.startTime,
    required this.endTime,
    this.departmentId,
  });

  final String id;

  /// Human-readable label shown in chips and dropdowns, e.g. "Morning A".
  final String name;

  final ShiftType type;

  /// Local start time — stored as `'HH:mm'` in Firestore.
  final TimeOfDay startTime;

  /// Local end time — stored as `'HH:mm'` in Firestore.
  final TimeOfDay endTime;

  /// Optional department scope; `null` means organisation-wide.
  final String? departmentId;

  Shift copyWith({
    String? id,
    String? name,
    ShiftType? type,
    TimeOfDay? startTime,
    TimeOfDay? endTime,
    String? departmentId,
  }) {
    return Shift(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      departmentId: departmentId ?? this.departmentId,
    );
  }

  /// Formats a [TimeOfDay] to `'HH:mm'` for Firestore storage.
  static String timeToString(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  /// Parses a `'HH:mm'` string from Firestore back to [TimeOfDay].
  static TimeOfDay timeFromString(String s) {
    final parts = s.split(':');
    return TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 0,
      minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
    );
  }
}

/// A concrete assignment of a [Shift] to an employee for a specific date.
class ShiftAssignment {
  const ShiftAssignment({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.shiftId,
    required this.shiftName,
    required this.date,
    this.note,
  });

  final String id;
  final String employeeId;
  final String employeeName;
  final String shiftId;

  /// Denormalised shift label for display without an extra lookup.
  final String shiftName;

  /// The calendar day (local midnight) of this assignment.
  final DateTime date;

  final String? note;

  ShiftAssignment copyWith({
    String? id,
    String? employeeId,
    String? employeeName,
    String? shiftId,
    String? shiftName,
    DateTime? date,
    String? note,
  }) {
    return ShiftAssignment(
      id: id ?? this.id,
      employeeId: employeeId ?? this.employeeId,
      employeeName: employeeName ?? this.employeeName,
      shiftId: shiftId ?? this.shiftId,
      shiftName: shiftName ?? this.shiftName,
      date: date ?? this.date,
      note: note ?? this.note,
    );
  }
}
