import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/errors/failure.dart';
import '../../../core/firebase_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/expense_repository_impl.dart';
import '../domain/expense_claim.dart';
import 'package:firebase_storage/firebase_storage.dart';

/// Firebase Storage singleton (mirrors the pattern in firebase_providers.dart).
final firebaseStorageProvider = Provider<FirebaseStorage>(
  (ref) => FirebaseStorage.instance,
);

/// Dependency-injected expense repository.
final expenseRepositoryProvider = Provider<ExpenseRepositoryImpl>((ref) {
  return ExpenseRepositoryImpl(
    ref.watch(firestoreProvider),
    ref.watch(firebaseStorageProvider),
  );
});

/// Live stream of the signed-in employee's own expense claims.
final myExpensesProvider = StreamProvider<List<ExpenseClaim>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref
      .watch(expenseRepositoryProvider)
      .watchMyExpenses(user.uid);
});

/// Live stream of all pending claims (HR / finance queue).
final pendingExpensesProvider = StreamProvider<List<ExpenseClaim>>((ref) {
  return ref.watch(expenseRepositoryProvider).watchPendingExpenses();
});

// ── Submission form state ─────────────────────────────────────────────────────

class ExpenseFormState {
  const ExpenseFormState({
    this.title = '',
    this.amount = '',
    this.currency = 'USD',
    this.category = ExpenseCategory.travel,
    this.date,
    this.notes = '',
  });

  final String title;
  final String amount;
  final String currency;
  final ExpenseCategory category;
  final DateTime? date;
  final String notes;

  ExpenseFormState copyWith({
    String? title,
    String? amount,
    String? currency,
    ExpenseCategory? category,
    DateTime? date,
    String? notes,
  }) {
    return ExpenseFormState(
      title: title ?? this.title,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      category: category ?? this.category,
      date: date ?? this.date,
      notes: notes ?? this.notes,
    );
  }
}

// ── Submission controller ─────────────────────────────────────────────────────

/// Validates the form and calls [ExpenseRepositoryImpl.submitClaim], uploading
/// the receipt via Firebase Storage when provided.
class ExpenseSubmissionController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<bool> submit(ExpenseFormState form, [XFile? receipt]) {
    return _run(() async {
      final user = ref.read(currentUserProvider);
      if (user == null) throw UnauthenticatedFailure();

      if (form.title.trim().isEmpty) {
        throw const ValidationFailure('Title is required.');
      }
      final parsedAmount = double.tryParse(form.amount);
      if (parsedAmount == null || parsedAmount <= 0) {
        throw const ValidationFailure('Enter a valid amount.');
      }
      final date = form.date;
      if (date == null) {
        throw const ValidationFailure('Pick a date for the expense.');
      }

      final claim = ExpenseClaim(
        id: '',
        employeeId: user.uid,
        employeeName: user.displayName ?? user.email,
        title: form.title.trim(),
        amount: parsedAmount,
        currency: form.currency,
        category: form.category,
        date: date,
        submittedAt: DateTime.now(),
        notes: form.notes.trim().isEmpty ? null : form.notes.trim(),
      );

      final file = receipt == null ? null : File(receipt.path);
      await ref
          .read(expenseRepositoryProvider)
          .submitClaim(claim, file);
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

final expenseSubmissionControllerProvider =
    AsyncNotifierProvider<ExpenseSubmissionController, void>(
  ExpenseSubmissionController.new,
);

// ── Review controller ─────────────────────────────────────────────────────────

/// Approves or rejects a pending expense claim.
class ExpenseReviewController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<bool> review(String id, ExpenseStatus status) {
    return _run(() async {
      final user = ref.read(currentUserProvider);
      if (user == null) throw UnauthenticatedFailure();

      await ref
          .read(expenseRepositoryProvider)
          .reviewClaim(id, status, user.uid);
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

final expenseReviewControllerProvider =
    AsyncNotifierProvider<ExpenseReviewController, void>(
  ExpenseReviewController.new,
);
