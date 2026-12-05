import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../../auth/domain/user_permissions.dart';
import '../../../core/errors/failure.dart';
import '../../../core/firebase_providers.dart';
import '../data/leave_repository_impl.dart';
import '../domain/leave_repository.dart';
import '../domain/leave_request.dart';

/// Dependency-injected leave repository.
final leaveRepositoryProvider = Provider<LeaveRepository>((ref) {
  return LeaveRepositoryImpl(ref.watch(firestoreProvider));
});

/// Live pending-request queue (StreamProvider for realtime data).
final pendingLeaveProvider = StreamProvider<List<LeaveRequest>>((ref) {
  return ref.watch(leaveRepositoryProvider).watchPending();
});

/// Request history of the currently signed-in employee.
final myLeaveHistoryProvider = StreamProvider<List<LeaveRequest>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref
      .watch(leaveRepositoryProvider)
      .watchEmployeeRequests(user.uid);
});

/// Submission form state.
class LeaveRequestFormState {
  const LeaveRequestFormState({
    this.type = LeaveType.annual,
    this.startDate,
    this.endDate,
    this.reason = '',
  });

  final LeaveType type;
  final DateTime? startDate;
  final DateTime? endDate;
  final String reason;

  LeaveRequestFormState copyWith({
    LeaveType? type,
    DateTime? startDate,
    DateTime? endDate,
    String? reason,
  }) {
    return LeaveRequestFormState(
      type: type ?? this.type,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      reason: reason ?? this.reason,
    );
  }
}

class LeaveRequestFormController extends Notifier<LeaveRequestFormState> {
  @override
  LeaveRequestFormState build() => const LeaveRequestFormState();

  void setType(LeaveType type) => state = state.copyWith(type: type);
  void setStartDate(DateTime? date) =>
      state = state.copyWith(startDate: date);
  void setEndDate(DateTime? date) => state = state.copyWith(endDate: date);
  void setReason(String value) => state = state.copyWith(reason: value);
}

final leaveRequestFormProvider =
    NotifierProvider<LeaveRequestFormController, LeaveRequestFormState>(
  LeaveRequestFormController.new,
);

/// Handles leave submission with client-side validation of date
/// boundaries and balance availability.
class LeaveSubmissionController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  /// Returns `true` when submission succeeded; throws [Failure]
  /// otherwise (validated by the UI's ref.listen).
  Future<bool> submit(LeaveRequestFormState form) {
    return _run(() async {
      final user = ref.read(currentUserProvider);
      if (user == null) throw UnauthenticatedFailure();

      final start = form.startDate;
      final end = form.endDate;
      if (start == null || end == null) {
        throw const ValidationFailure('Pick a start and end date.');
      }
      if (end.isBefore(start)) {
        throw const ValidationFailure(
          'The end date cannot be before the start date.',
        );
      }
      if (start.isBefore(DateTime.now().subtract(const Duration(days: 1)))) {
        throw const ValidationFailure(
          'Leave cannot start in the past.',
        );
      }

      final request = LeaveRequest(
        id: '',
        employeeId: user.uid,
        employeeName: user.displayName ?? user.email,
        type: form.type,
        startDate: start,
        endDate: end,
        status: LeaveStatus.pending,
        requestedAt: DateTime.now(),
        reason: form.reason.trim().isEmpty ? null : form.reason.trim(),
      );

      // Balance availability check against the requested category.
      final balance = await ref.read(leaveRepositoryProvider).balance(
            employeeId: user.uid,
            type: form.type,
          );
      if (request.workingDays > balance.remainingDays) {
        throw const ValidationFailure(
          'Not enough leave balance for this request.',
        );
      }

      await ref.read(leaveRepositoryProvider).submit(request);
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

final leaveSubmissionControllerProvider =
    AsyncNotifierProvider<LeaveSubmissionController, void>(
  LeaveSubmissionController.new,
);

/// Executes review transitions via Firestore transactions.
class LeaveReviewController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<bool> review(LeaveRequest request, LeaveStatus newStatus) {
    return _run(() async {
      final user = ref.read(currentUserProvider);
      if (user == null || !user.canApproveLeave) {
        throw PermissionDeniedFailure();
      }

      await ref.read(leaveRepositoryProvider).review(
            requestId: request.id,
            newStatus: newStatus,
            reviewerId: user.uid,
          );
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

final leaveReviewControllerProvider =
    AsyncNotifierProvider<LeaveReviewController, void>(
  LeaveReviewController.new,
);
