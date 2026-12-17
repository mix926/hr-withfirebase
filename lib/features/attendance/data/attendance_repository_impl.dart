import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/failure.dart';
import '../domain/attendance_record.dart';
import '../domain/attendance_repository.dart';

/// Firestore-backed [AttendanceRepository].
///
/// Clock events write `FieldValue.serverTimestamp()` to avoid relying on
/// client device clocks, and the deterministic document id
/// `{employeeId}_{yyyy-MM-dd}` plus a status check prevents duplicate
/// entries and double writes.
class AttendanceRepositoryImpl implements AttendanceRepository {
  AttendanceRepositoryImpl(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _logs =>
      _firestore.collection('attendance_logs');

  String _docId(String employeeId, DateTime day) =>
      '${employeeId}_${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  DateTime _localDay(DateTime now) => DateTime(now.year, now.month, now.day);

  AttendanceRecord _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return AttendanceRecord(
      id: doc.id,
      employeeId: (data['employeeId'] as String?) ?? '',
      date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      clockIn: (data['clockIn'] as Timestamp?)?.toDate(),
      clockOut: (data['clockOut'] as Timestamp?)?.toDate(),
      note: data['note'] as String?,
    );
  }

  @override
  Stream<List<AttendanceRecord>> watchToday() {
    final startOfDay =
        Timestamp.fromDate(_localDay(DateTime.now()));
    // Firestore rule: when using an inequality filter on a field, the first
    // orderBy must be on that same field.  Order by 'date' first, then
    // 'clockIn' for deterministic tie-breaking within the same day.
    return _logs
        .where('date', isGreaterThanOrEqualTo: startOfDay)
        .orderBy('date', descending: false)
        .orderBy('clockIn', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(_fromDoc).toList());
  }

  @override
  Stream<List<AttendanceRecord>> watchEmployeeHistory(String employeeId) {
    return _logs
        .where('employeeId', isEqualTo: employeeId)
        .orderBy('date', descending: true)
        .limit(30)
        .snapshots()
        .map((snap) => snap.docs.map(_fromDoc).toList());
  }

  @override
  Future<void> clockIn({required String employeeId, String? note}) {
    return _guard(() async {
      final docId = _docId(employeeId, DateTime.now());
      final ref = _logs.doc(docId);
      final snap = await ref.get();

      if (snap.exists && (snap.data()?['clockIn'] != null)) {
        throw const ValidationFailure('You are already clocked in today.');
      }

      await ref.set(<String, dynamic>{
        'employeeId': employeeId,
        'date': Timestamp.fromDate(_localDay(DateTime.now())),
        'clockIn': FieldValue.serverTimestamp(),
        'clockOut': null,
        'note': note,
      });
    });
  }

  @override
  Future<void> clockOut({required String employeeId}) {
    return _guard(() async {
      final docId = _docId(employeeId, DateTime.now());
      final ref = _logs.doc(docId);
      final snap = await ref.get();

      if (!snap.exists || snap.data()?['clockIn'] == null) {
        throw const ValidationFailure('You must clock in before clocking out.');
      }
      if (snap.data()?['clockOut'] != null) {
        throw const ValidationFailure('You are already clocked out today.');
      }

      await ref.update(<String, dynamic>{
        'clockOut': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<T> _guard<T>(Future<T> Function() action) {
    return action().catchError((Object error, StackTrace stackTrace) {
      throw mapFirebaseError(error, stackTrace: stackTrace);
    });
  }
}
