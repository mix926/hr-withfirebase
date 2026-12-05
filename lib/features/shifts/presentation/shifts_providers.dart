import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../../core/errors/failure.dart';
import '../../../core/firebase_providers.dart';
import '../data/shift_repository_impl.dart';
import '../domain/shift.dart';

// ── Repository ────────────────────────────────────────────────────────────

final shiftRepositoryProvider = Provider<ShiftRepositoryImpl>((ref) {
  return ShiftRepositoryImpl(ref.watch(firestoreProvider));
});

// ── Shift definitions ─────────────────────────────────────────────────────

/// Live stream of all shift definitions.
final shiftsStreamProvider = StreamProvider<List<Shift>>((ref) {
  return ref.watch(shiftRepositoryProvider).watchShifts();
});

// ── Week navigation ───────────────────────────────────────────────────────

/// Keeps and navigates the ISO Monday that anchors the visible week.
class SelectedWeekController extends Notifier<DateTime> {
  @override
  DateTime build() => _mondayOf(DateTime.now());

  void previousWeek() => state = state.subtract(const Duration(days: 7));

  void nextWeek() => state = state.add(const Duration(days: 7));

  /// Snap to the Monday containing [day].
  void goToWeek(DateTime day) => state = _mondayOf(day);

  /// Returns the Monday of the week containing [date].
  static DateTime _mondayOf(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    return d.subtract(Duration(days: d.weekday - 1));
  }
}

final selectedWeekProvider =
    NotifierProvider<SelectedWeekController, DateTime>(
  SelectedWeekController.new,
);

// ── Week assignments ──────────────────────────────────────────────────────

/// All assignments in the week selected by [selectedWeekProvider].
final weekAssignmentsProvider = StreamProvider<List<ShiftAssignment>>((ref) {
  final weekStart = ref.watch(selectedWeekProvider);
  return ref.watch(shiftRepositoryProvider).watchAssignments(weekStart);
});

// ── My shifts ─────────────────────────────────────────────────────────────

/// All assignments for the currently signed-in employee.
final myShiftsProvider = StreamProvider<List<ShiftAssignment>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref.watch(shiftRepositoryProvider).watchMyAssignments(user.uid);
});

// ── Mutation controller ───────────────────────────────────────────────────

/// Handles assign and delete mutations with loading/data/error state.
class ShiftController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<void> assignShift({
    required String employeeId,
    required String employeeName,
    required String shiftId,
    required String shiftName,
    required DateTime date,
    String? note,
  }) {
    return _run(() async {
      final user = ref.read(currentUserProvider);
      if (user == null) throw UnauthenticatedFailure();
      await ref.read(shiftRepositoryProvider).assignShift(
            employeeId: employeeId,
            employeeName: employeeName,
            shiftId: shiftId,
            shiftName: shiftName,
            date: date,
            note: note,
          );
    });
  }

  Future<void> deleteAssignment(String id) {
    return _run(() async {
      final user = ref.read(currentUserProvider);
      if (user == null) throw UnauthenticatedFailure();
      await ref.read(shiftRepositoryProvider).deleteAssignment(id);
    });
  }

  Future<void> _run(Future<void> Function() action) {
    final future = action();
    return future.then((_) {
      if (ref.mounted) state = const AsyncData<void>(null);
    }).catchError((Object error, StackTrace stackTrace) {
      if (ref.mounted) state = AsyncError(error, stackTrace);
      throw error;
    });
  }
}

final shiftControllerProvider =
    AsyncNotifierProvider<ShiftController, void>(ShiftController.new);
