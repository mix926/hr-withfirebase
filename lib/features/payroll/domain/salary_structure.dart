/// Salary breakdown for one employee, effective from [effectiveDate].
///
/// All monetary amounts are in [currency] (default USD).
class SalaryStructure {
  const SalaryStructure({
    required this.id,
    required this.employeeId,
    required this.baseSalary,
    this.transportAllowance = 0,
    this.housingAllowance = 0,
    this.mealAllowance = 0,
    this.overtimePay = 0,
    this.bonus = 0,
    this.taxDeduction = 0,
    this.nssf = 0,
    this.unpaidLeaveDeduction = 0,
    required this.effectiveDate,
    this.currency = 'USD',
  });

  final String id;
  final String employeeId;

  // ── Earnings ────────────────────────────────────────────────────────────────
  final double baseSalary;
  final double transportAllowance;
  final double housingAllowance;
  final double mealAllowance;
  final double overtimePay;
  final double bonus;

  // ── Deductions ───────────────────────────────────────────────────────────────
  final double taxDeduction;
  final double nssf;
  final double unpaidLeaveDeduction;

  final DateTime effectiveDate;
  final String currency;

  double get grossSalary =>
      baseSalary +
      transportAllowance +
      housingAllowance +
      mealAllowance +
      overtimePay +
      bonus;

  double get netSalary =>
      grossSalary - taxDeduction - nssf - unpaidLeaveDeduction;

  SalaryStructure copyWith({
    String? id,
    String? employeeId,
    double? baseSalary,
    double? transportAllowance,
    double? housingAllowance,
    double? mealAllowance,
    double? overtimePay,
    double? bonus,
    double? taxDeduction,
    double? nssf,
    double? unpaidLeaveDeduction,
    DateTime? effectiveDate,
    String? currency,
  }) {
    return SalaryStructure(
      id: id ?? this.id,
      employeeId: employeeId ?? this.employeeId,
      baseSalary: baseSalary ?? this.baseSalary,
      transportAllowance: transportAllowance ?? this.transportAllowance,
      housingAllowance: housingAllowance ?? this.housingAllowance,
      mealAllowance: mealAllowance ?? this.mealAllowance,
      overtimePay: overtimePay ?? this.overtimePay,
      bonus: bonus ?? this.bonus,
      taxDeduction: taxDeduction ?? this.taxDeduction,
      nssf: nssf ?? this.nssf,
      unpaidLeaveDeduction: unpaidLeaveDeduction ?? this.unpaidLeaveDeduction,
      effectiveDate: effectiveDate ?? this.effectiveDate,
      currency: currency ?? this.currency,
    );
  }
}
