import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../employees/presentation/employees_providers.dart';
import '../../profile/presentation/profile_providers.dart';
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

/// Resolves a single employee's display name for the attendance team log.
///
/// Resolution order:
///   1. `users/{uid}.displayName`  — via [profileRepositoryProvider]
///   2. `users/{uid}.email`        — fallback if displayName is blank
///   3. `employees/{uid}` first+last name — via [employeeRepositoryProvider]
///   4. The raw uid string         — final fallback so the UI always renders
///
/// All Firestore reads go through their respective repositories; this
/// provider contains no inline [FirebaseFirestore] references.
final employeeDisplayNameProvider =
    FutureProvider.family<String, String>((ref, uid) async {
  // --- 1 & 2: users/{uid} via ProfileRepository ---------------------------
  try {
    final profileRepo = ref.read(profileRepositoryProvider);
    final profile = await profileRepo.watchProfile(uid).first;
    if (profile != null) {
      if (profile.displayName.isNotEmpty) return profile.displayName;
      if (profile.email.isNotEmpty) return profile.email;
    }
  } catch (_) {
    // Network failure — continue to next fallback.
  }

  // --- 3: employees/{uid} via EmployeeRepository --------------------------
  try {
    final employeeRepo = ref.read(employeeRepositoryProvider);
    final employee = await employeeRepo.findById(uid);
    if (employee != null) {
      final name =
          '${employee.firstName} ${employee.lastName}'.trim();
      if (name.isNotEmpty) return name;
    }
  } catch (_) {
    // Network failure — fall through to uid.
  }

  // --- 4: uid as last resort ----------------------------------------------
  return uid;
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
