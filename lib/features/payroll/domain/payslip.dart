import 'salary_structure.dart';

/// A generated payslip for one employee for one calendar month.
class Payslip {
  const Payslip({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.month,
    required this.year,
    required this.salaryStructure,
    required this.generatedAt,
    this.status = 'draft',
  });

  final String id;
  final String employeeId;
  final String employeeName;

  /// Calendar month (1–12).
  final int month;

  /// Four-digit year.
  final int year;

  final SalaryStructure salaryStructure;
  final DateTime generatedAt;

  /// Either `'draft'` or `'finalized'`.
  final String status;

  bool get isFinalized => status == 'finalized';

  Payslip copyWith({
    String? id,
    String? employeeId,
    String? employeeName,
    int? month,
    int? year,
    SalaryStructure? salaryStructure,
    DateTime? generatedAt,
    String? status,
  }) {
    return Payslip(
      id: id ?? this.id,
      employeeId: employeeId ?? this.employeeId,
      employeeName: employeeName ?? this.employeeName,
      month: month ?? this.month,
      year: year ?? this.year,
      salaryStructure: salaryStructure ?? this.salaryStructure,
      generatedAt: generatedAt ?? this.generatedAt,
      status: status ?? this.status,
    );
  }
}
