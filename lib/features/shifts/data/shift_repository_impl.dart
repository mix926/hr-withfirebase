import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/failure.dart';
import '../domain/shift.dart';

/// Firestore-backed shift and assignment repository.
///
/// Collections:
/// - `shifts`            — reusable shift definitions.
/// - `shift_assignments` — per-employee, per-day assignment records.
///
/// Every public method is wrapped in [_guard] so [FirebaseException]s are
/// mapped to typed domain [Failure]s before reaching the presentation layer.
class ShiftRepositoryImpl {
  ShiftRepositoryImpl(this._firestore);

  final FirebaseFirestore _firestore;
  final _uuid = const Uuid();

  CollectionReference<Map<String, dynamic>> get _shifts =>
      _firestore.collection('shifts');

  CollectionReference<Map<String, dynamic>> get _assignments =>
      _firestore.collection('shift_assignments');

  // ── Serialisation helpers ─────────────────────────────────────────────────

  Shift _shiftFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return Shift(
      id: doc.id,
      name: (data['name'] as String?) ?? '',
      type: ShiftType.values.asNameMap()[data['type'] as String?] ??
          ShiftType.flexible,
      startTime: Shift.timeFromString((data['startTime'] as String?) ?? '09:00'),
      endTime: Shift.timeFromString((data['endTime'] as String?) ?? '17:00'),
      departmentId: data['departmentId'] as String?,
    );
  }

  Map<String, dynamic> _shiftToMap(Shift s) => <String, dynamic>{
        'name': s.name,
        'type': s.type.name,
        'startTime': Shift.timeToString(s.startTime),
        'endTime': Shift.timeToString(s.endTime),
        'departmentId': s.departmentId,
      };

  ShiftAssignment _assignmentFromDoc(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return ShiftAssignment(
      id: doc.id,
      employeeId: (data['employeeId'] as String?) ?? '',
      employeeName: (data['employeeName'] as String?) ?? '',
      shiftId: (data['shiftId'] as String?) ?? '',
      shiftName: (data['shiftName'] as String?) ?? '',
      date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      note: data['note'] as String?,
    );
  }

  // ── Streams ───────────────────────────────────────────────────────────────

  /// All shift definitions, ordered by name.
  Stream<List<Shift>> watchShifts() {
    return _shifts
        .orderBy('name')
        .snapshots()
        .map((snap) => snap.docs.map(_shiftFromDoc).toList());
  }

  /// All assignments whose date falls within the 7-day window starting
  /// at [weekStart] (inclusive) and ending at [weekStart] + 6 days
  /// (inclusive).
  ///
  /// Firestore range query on `date` requires a composite index on
  /// `shift_assignments`: `date ASC`.
  Stream<List<ShiftAssignment>> watchAssignments(DateTime weekStart) {
    final start = Timestamp.fromDate(
      DateTime(weekStart.year, weekStart.month, weekStart.day),
    );
    final end = Timestamp.fromDate(
      DateTime(weekStart.year, weekStart.month, weekStart.day + 6, 23, 59, 59),
    );
    return _assignments
        .where('date', isGreaterThanOrEqualTo: start)
        .where('date', isLessThanOrEqualTo: end)
        .orderBy('date')
        .snapshots()
        .map((snap) => snap.docs.map(_assignmentFromDoc).toList());
  }

  /// All assignments for a specific employee, ordered by date descending.
  Stream<List<ShiftAssignment>> watchMyAssignments(String employeeId) {
    return _assignments
        .where('employeeId', isEqualTo: employeeId)
        .orderBy('date', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(_assignmentFromDoc).toList());
  }

  // ── Mutations ─────────────────────────────────────────────────────────────

  /// Creates or overwrites a shift definition.
  ///
  /// If [shift.id] is empty a new document is created; otherwise the
  /// existing document is fully replaced.
  Future<void> upsertShift(Shift shift) {
    return _guard(() async {
      final data = _shiftToMap(shift);
      if (shift.id.isEmpty) {
        await _shifts.add(data);
      } else {
        await _shifts.doc(shift.id).set(data);
      }
    });
  }

  /// Creates a new shift assignment document.
  Future<void> assignShift({
    required String employeeId,
    required String employeeName,
    required String shiftId,
    required String shiftName,
    required DateTime date,
    String? note,
  }) {
    return _guard(() async {
      final id = _uuid.v4();
      await _assignments.doc(id).set(<String, dynamic>{
        'employeeId': employeeId,
        'employeeName': employeeName,
        'shiftId': shiftId,
        'shiftName': shiftName,
        'date': Timestamp.fromDate(
          DateTime(date.year, date.month, date.day),
        ),
        'note': note,
      });
    });
  }

  /// Removes an assignment by its document id.
  Future<void> deleteAssignment(String id) {
    return _guard(() => _assignments.doc(id).delete());
  }

  // ── Error boundary ────────────────────────────────────────────────────────

  Future<T> _guard<T>(Future<T> Function() action) {
    return action().catchError((Object error, StackTrace stackTrace) {
      throw mapFirebaseError(error, stackTrace: stackTrace);
    });
  }
}
