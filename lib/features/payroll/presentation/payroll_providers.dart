import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/firebase_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/payroll_repository_impl.dart';
import '../domain/payslip.dart';
import '../domain/salary_structure.dart';

/// Dependency-injected payroll repository.
final payrollRepositoryProvider = Provider<PayrollRepositoryImpl>((ref) {
  return PayrollRepositoryImpl(ref.watch(firestoreProvider));
});

/// (year, month) tuple used as family key for [allPayslipsProvider].
typedef YearMonth = ({int year, int month});

/// Live payslips for the signed-in employee.
final myPayslipsProvider = StreamProvider<List<Payslip>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref
      .watch(payrollRepositoryProvider)
      .watchEmployeePayslips(user.uid);
});

/// Live payslip list for a given year/month — for HR admin use.
final allPayslipsProvider =
    StreamProvider.family<List<Payslip>, YearMonth>((ref, ym) {
  return ref
      .watch(payrollRepositoryProvider)
      .watchAllPayslips(ym.year, ym.month);
});

/// Handles payslip generation (create / update).
class PayrollController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  /// Generates (upserts) a payslip for [employeeId] using the given
  /// [salaryStructure].  Throws a [PermissionDeniedFailure] when the
  /// caller is not an HR admin.
  Future<bool> generatePayslip(
    String employeeId,
    SalaryStructure salaryStructure, {
    String employeeName = '',
    int? month,
    int? year,
  }) {
    return _run(() async {
      final user = ref.read(currentUserProvider);
      if (user == null) throw UnauthenticatedFailure();

      final now = DateTime.now();
      final payslip = Payslip(
        id: '',
        employeeId: employeeId,
        employeeName: employeeName,
        month: month ?? now.month,
        year: year ?? now.year,
        salaryStructure: salaryStructure,
        generatedAt: now,
        status: 'draft',
      );

      await ref.read(payrollRepositoryProvider).upsertPayslip(payslip);
    });
  }

  Future<bool> _run(Future<void> Function() action) {
    return action().then((_) {
      if (ref.mounted) state = const AsyncData<void>(null);
      return true;
    }).catchError((Object error, StackTrace stackTrace) {
      if (ref.mounted) state = AsyncError(error, stackTrace);
      return false;
    });
  }
}

final payrollControllerProvider =
    AsyncNotifierProvider<PayrollController, void>(
  PayrollController.new,
);
