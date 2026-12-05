import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/onboarding_repository_impl.dart';
import '../domain/onboarding_task.dart';

/// Dependency-injected repository.
final onboardingRepositoryProvider =
    Provider<OnboardingRepositoryImpl>((ref) {
  return OnboardingRepositoryImpl(ref.watch(firestoreProvider));
});

/// Live checklist for the currently signed-in employee.
final myOnboardingProvider =
    StreamProvider<List<OnboardingTask>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref
      .watch(onboardingRepositoryProvider)
      .watchEmployeeTasks(user.uid);
});

/// Handles task-completion and default-task-creation mutations.
///
/// The spec asks for a sync [Notifier] wrapping async work.  We hold an
/// [AsyncValue] in state so the UI can react to loading / error.
class OnboardingController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  /// Marks a task completed.
  Future<void> completeTask(String taskId) => _run(
        () => ref
            .read(onboardingRepositoryProvider)
            .completeTask(taskId),
      );

  /// Creates the standard 10-task checklist for [employeeId].
  Future<void> createDefaultTasks(String employeeId) => _run(
        () => ref
            .read(onboardingRepositoryProvider)
            .createDefaultTasks(employeeId),
      );

  Future<void> _run(Future<void> Function() action) {
    state = const AsyncLoading();
    return action().then((_) {
      if (ref.mounted) state = const AsyncData<void>(null);
    }).catchError((Object error, StackTrace stackTrace) {
      if (ref.mounted) state = AsyncError(error, stackTrace);
    });
  }
}

final onboardingControllerProvider =
    NotifierProvider<OnboardingController, AsyncValue<void>>(
  OnboardingController.new,
);
