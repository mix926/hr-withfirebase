import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/failure.dart';
import '../domain/payslip.dart';
import '../domain/salary_structure.dart';

/// Firestore-backed payroll repository.
///
/// Each payslip is stored as a flat document in `payroll_records` with the
/// nested [SalaryStructure] serialized as a sub-map.  Timestamps are always
/// stored as Firestore [Timestamp]s and converted back to [DateTime] on read.
class PayrollRepositoryImpl {
  PayrollRepositoryImpl(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _records =>
      _firestore.collection('payroll_records');

  // ── Serialization ────────────────────────────────────────────────────────────

  Map<String, dynamic> _structureToMap(SalaryStructure s) => {
        'id': s.id,
        'employeeId': s.employeeId,
        'baseSalary': s.baseSalary,
        'transportAllowance': s.transportAllowance,
        'housingAllowance': s.housingAllowance,
        'mealAllowance': s.mealAllowance,
        'overtimePay': s.overtimePay,
        'bonus': s.bonus,
        'taxDeduction': s.taxDeduction,
        'nssf': s.nssf,
        'unpaidLeaveDeduction': s.unpaidLeaveDeduction,
        'effectiveDate': Timestamp.fromDate(s.effectiveDate),
        'currency': s.currency,
      };

  SalaryStructure _structureFromMap(Map<String, dynamic> m) {
    return SalaryStructure(
      id: (m['id'] as String?) ?? '',
      employeeId: (m['employeeId'] as String?) ?? '',
      baseSalary: (m['baseSalary'] as num?)?.toDouble() ?? 0,
      transportAllowance:
          (m['transportAllowance'] as num?)?.toDouble() ?? 0,
      housingAllowance: (m['housingAllowance'] as num?)?.toDouble() ?? 0,
      mealAllowance: (m['mealAllowance'] as num?)?.toDouble() ?? 0,
      overtimePay: (m['overtimePay'] as num?)?.toDouble() ?? 0,
      bonus: (m['bonus'] as num?)?.toDouble() ?? 0,
      taxDeduction: (m['taxDeduction'] as num?)?.toDouble() ?? 0,
      nssf: (m['nssf'] as num?)?.toDouble() ?? 0,
      unpaidLeaveDeduction:
          (m['unpaidLeaveDeduction'] as num?)?.toDouble() ?? 0,
      effectiveDate:
          (m['effectiveDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      currency: (m['currency'] as String?) ?? 'USD',
    );
  }

  Map<String, dynamic> _toMap(Payslip p) => {
        'employeeId': p.employeeId,
        'employeeName': p.employeeName,
        'month': p.month,
        'year': p.year,
        'salaryStructure': _structureToMap(p.salaryStructure),
        'generatedAt': Timestamp.fromDate(p.generatedAt),
        'status': p.status,
      };

  Payslip _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final structureRaw =
        (data['salaryStructure'] as Map<String, dynamic>?) ??
            const <String, dynamic>{};
    return Payslip(
      id: doc.id,
      employeeId: (data['employeeId'] as String?) ?? '',
      employeeName: (data['employeeName'] as String?) ?? '',
      month: (data['month'] as int?) ?? 1,
      year: (data['year'] as int?) ?? DateTime.now().year,
      salaryStructure: _structureFromMap(structureRaw),
      generatedAt:
          (data['generatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      status: (data['status'] as String?) ?? 'draft',
    );
  }

  // ── Queries ──────────────────────────────────────────────────────────────────

  /// Live stream of a single employee's payslips, newest first.
  Stream<List<Payslip>> watchEmployeePayslips(String employeeId) {
    return _records
        .where('employeeId', isEqualTo: employeeId)
        .orderBy('year', descending: true)
        .orderBy('month', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(_fromDoc).toList())
        .handleError((Object error, StackTrace stack) {
      throw mapFirebaseError(error, stackTrace: stack);
    });
  }

  /// Live stream of all payslips for a specific year/month (HR admin).
  Stream<List<Payslip>> watchAllPayslips(int year, int month) {
    return _records
        .where('year', isEqualTo: year)
        .where('month', isEqualTo: month)
        .orderBy('employeeName')
        .snapshots()
        .map((snap) => snap.docs.map(_fromDoc).toList())
        .handleError((Object error, StackTrace stack) {
      throw mapFirebaseError(error, stackTrace: stack);
    });
  }

  /// Creates or overwrites the payslip document for the given payslip.
  ///
  /// Uses `SetOptions(merge: false)` so the full document is replaced on
  /// each call, keeping the stored structure in sync with the domain object.
  Future<void> upsertPayslip(Payslip payslip) {
    return _guard(() async {
      if (payslip.id.isEmpty) {
        await _records.add(_toMap(payslip));
      } else {
        await _records.doc(payslip.id).set(_toMap(payslip));
      }
    });
  }

  Future<T> _guard<T>(Future<T> Function() action) {
    return action().catchError((Object error, StackTrace stackTrace) {
      throw mapFirebaseError(error, stackTrace: stackTrace);
    });
  }
}
