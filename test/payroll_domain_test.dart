import 'package:flutter_test/flutter_test.dart';

import 'package:hr_withfirebase/features/payroll/domain/payslip.dart';
import 'package:hr_withfirebase/features/payroll/domain/salary_structure.dart';

SalaryStructure _structure() {
  return SalaryStructure(
    id: 's1',
    employeeId: 'e1',
    baseSalary: 3000,
    transportAllowance: 200,
    housingAllowance: 500,
    mealAllowance: 100,
    overtimePay: 50,
    bonus: 300,
    taxDeduction: 400,
    nssf: 180,
    unpaidLeaveDeduction: 70,
    effectiveDate: DateTime(2026, 1, 1),
  );
}

void main() {
  group('SalaryStructure', () {
    test('grossSalary sums every earning component', () {
      expect(_structure().grossSalary, 4150);
    });

    test('netSalary subtracts every deduction', () {
      expect(_structure().netSalary, 3500);
    });

    test('empty structure pays zero', () {
      final empty = SalaryStructure(
        id: 's2',
        employeeId: 'e2',
        baseSalary: 0,
        effectiveDate: DateTime(2026, 1, 1),
      );
      expect(empty.grossSalary, 0);
      expect(empty.netSalary, 0);
    });

    test('copyWith only changes the given components', () {
      final raised = _structure().copyWith(baseSalary: 3500, bonus: 0);
      expect(raised.baseSalary, 3500);
      expect(raised.bonus, 0);
      expect(raised.transportAllowance, 200);
      expect(raised.grossSalary, 4350);
    });
  });

  group('Payslip', () {
    test('isFinalized follows the status field', () {
      final draft = _payslip();
      expect(draft.isFinalized, isFalse);

      final finalized = draft.copyWith(status: 'finalized');
      expect(finalized.isFinalized, isTrue);
    });

    test('copyWith preserves the embedded salary structure', () {
      final payslip = _payslip();
      final updated =
          payslip.copyWith(status: 'finalized', month: 12, year: 2026);
      expect(updated.salaryStructure.baseSalary, 3000);
      expect(updated.month, 12);
      expect(updated.employeeName, 'Test Employee');
    });
  });
}

Payslip _payslip() {
  return Payslip(
    id: 'p1',
    employeeId: 'e1',
    employeeName: 'Test Employee',
    month: 11,
    year: 2026,
    salaryStructure: _structure().copyWith(
      effectiveDate: DateTime(2026, 1, 1),
    ),
    generatedAt: DateTime(2026, 11, 30),
  );
}
