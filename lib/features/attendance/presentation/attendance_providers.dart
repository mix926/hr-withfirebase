import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../../core/errors/failure.dart';
import '../../../core/firebase_providers.dart';
import '../data/attendance_repository_impl.dart';
import '../domain/attendance_record.dart';
import '../domain/attendance_repository.dart';

/// Dependency-injected attendance repository.
final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  return AttendanceRepositoryImpl(ref.watch(firestoreProvider));
});

/// Live attendance log for today (whole team).
final todayAttendanceProvider = StreamProvider<List<AttendanceRecord>>((ref) {
  return ref.watch(attendanceRepositoryProvider).watchToday();
});

/// The signed-in employee's attendance history.
final myAttendanceProvider = StreamProvider<List<AttendanceRecord>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref
      .watch(attendanceRepositoryProvider)
      .watchEmployeeHistory(user.uid);
});

/// Today's record of the signed-in employee (or `null` if absent).
final myTodayRecordProvider = Provider<AttendanceRecord?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  final records =
      ref.watch(myAttendanceProvider).value ?? const <AttendanceRecord>[];
  final todayKey =
      '${DateTime.now().year.toString().padLeft(4, '0')}-'
      '${DateTime.now().month.toString().padLeft(2, '0')}-'
      '${DateTime.now().day.toString().padLeft(2, '0')}';
  try {
    return records.firstWhere((r) => r.id.endsWith(todayKey));
  } on StateError {
    return null;
  }
});

/// State of the clock action: in-flight flag + last error message.
class ClockActionState {
  const ClockActionState({this.isInFlight = false, this.error});

  final bool isInFlight;
  final String? error;
}

/// Clock in / clock out controller with an in-flight flag that
/// immediately disables the action buttons to prevent duplicate entries.
class AttendanceClockController extends Notifier<ClockActionState> {
  @override
  ClockActionState build() => const ClockActionState();

  Future<void> clockIn() => _run(
        () => ref.read(attendanceRepositoryProvider).clockIn(
              employeeId: _requireUserId(),
            ),
      );

  Future<void> clockOut() => _run(
        () => ref.read(attendanceRepositoryProvider).clockOut(
              employeeId: _requireUserId(),
            ),
      );

  String _requireUserId() {
    final user = ref.read(currentUserProvider);
    if (user == null) throw UnauthenticatedFailure();
    return user.uid;
  }

  Future<void> _run(Future<void> Function() action) {
    // Concurrency guard: ignore taps while an operation is in flight.
    if (state.isInFlight) return Future.value();
    state = ClockActionState(isInFlight: true, error: state.error);

    return action().then((_) {
      if (ref.mounted) state = const ClockActionState();
    }).catchError((Object error) {
      if (ref.mounted) {
        state = ClockActionState(
          error: error is Failure ? error.message : 'Clock action failed.',
        );
      }
    });
  }
}

final attendanceClockControllerProvider =
    NotifierProvider<AttendanceClockController, ClockActionState>(
  AttendanceClockController.new,
);
