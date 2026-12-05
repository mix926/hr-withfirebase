import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase_providers.dart';
import '../../auth/domain/user_permissions.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/performance_repository_impl.dart';
import '../domain/performance_review.dart';

/// Dependency-injected repository.
final performanceRepositoryProvider =
    Provider<PerformanceRepositoryImpl>((ref) {
  return PerformanceRepositoryImpl(ref.watch(firestoreProvider));
});

/// Live review list for the currently signed-in employee.
final myReviewsProvider =
    StreamProvider<List<PerformanceReview>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref
      .watch(performanceRepositoryProvider)
      .watchEmployeeReviews(user.uid);
});

/// Live review list for the manager's / HR's direct reports.
/// Only populated for roles with [canApproveLeave] (manager / HR admin).
final teamReviewsProvider =
    StreamProvider<List<PerformanceReview>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null || !user.canApproveLeave) return const Stream.empty();
  return ref
      .watch(performanceRepositoryProvider)
      .watchTeamReviews(user.uid);
});

/// Handles save (upsert) and submit mutations with AsyncNotifier state.
class PerformanceController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  /// Persists a review document (create or update).
  Future<bool> saveReview(PerformanceReview review) {
    return _run(
      () => ref
          .read(performanceRepositoryProvider)
          .upsertReview(review),
    );
  }

  /// Submits a draft review (transitions to [ReviewStatus.submitted]).
  Future<bool> submitReview(String reviewId) {
    return _run(
      () => ref
          .read(performanceRepositoryProvider)
          .submitReview(reviewId),
    );
  }

  Future<bool> _run(Future<void> Function() action) {
    state = const AsyncLoading();
    return action().then((_) {
      if (ref.mounted) state = const AsyncData<void>(null);
      return true;
    }).catchError((Object error, StackTrace stackTrace) {
      if (ref.mounted) state = AsyncError(error, stackTrace);
      return false;
    });
  }
}

final performanceControllerProvider =
    AsyncNotifierProvider<PerformanceController, void>(
  PerformanceController.new,
);
