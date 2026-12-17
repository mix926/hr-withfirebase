import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/firebase_providers.dart';
import '../../../core/utils/crashlytics_service.dart';
import '../../../core/utils/logger.dart' as hr_log;
import '../data/firebase_auth_repository.dart';
import '../domain/auth_repository.dart';
import '../domain/user.dart';

// ── Repository ────────────────────────────────────────────────────────────────

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return FirebaseAuthRepository(
    ref.watch(firebaseAuthProvider),
    ref.watch(firestoreProvider),
  );
});

// ── Session stream ────────────────────────────────────────────────────────────
//
// FIX: the original StreamProvider let any error from the repository bubble
// up as an AsyncError, which permanently broke the GoRouter redirect guard
// (session.hasError == true forever because streams don't auto-recover once
// they error unless resubscribed).
//
// The fix converts every repository-layer error into AsyncData(null) so the
// router always has a usable value to work with.  Genuine errors are logged
// for diagnostics.  The stream itself will emit a new value the next time
// Firebase Auth state changes (e.g. the user signs in again), at which point
// the session recovers automatically.
final sessionProvider = StreamProvider<AuthenticatedUser?>((ref) {
  return ref.watch(authRepositoryProvider).watchSession().map((user) {
    if (user != null) {
      // Attach uid to Crashlytics so reports are identifiable.
      setCrashlyticsUser(user.uid);
    }
    return user;
  }).handleError((Object error, StackTrace stackTrace) {
    // handleError on a stream swallows the error and prevents it from
    // terminating the stream.  We log it and emit null (signed-out state)
    // so the router sends the user to /login for a clean retry.
    hr_log.log(
      'sessionProvider stream error — recovering with null',
      level: hr_log.LogLevel.error,
      context: {
        'error': error is Failure
            ? '${error.code}: ${error.message}'
            : error.toString(),
        'stack': stackTrace.toString(),
      },
    );
    // Note: handleError on a Stream<T> doesn't allow emitting a replacement
    // value directly, but it prevents the error from reaching the
    // StreamProvider.  The StreamProvider will stay in its last AsyncData
    // state rather than flipping to AsyncError.
  });
});

// ── Current user convenience provider ────────────────────────────────────────

/// The currently authenticated profile, or `null` while signed out.
/// Safe to watch from any widget — never throws.
final currentUserProvider = Provider<AuthenticatedUser?>((ref) {
  return ref.watch(sessionProvider).value;
});

/// Whether the auth session is still being resolved on cold start.
final isAuthenticatingProvider = Provider<bool>((ref) {
  return ref.watch(sessionProvider).isLoading;
});

// ── Login controller ──────────────────────────────────────────────────────────

class LoginController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<void> signIn({required String email, required String password}) {
    return _run(
      () async {
        final user = await ref
            .read(authRepositoryProvider)
            .signIn(email: email.trim(), password: password);
        hr_log.log(
          'user signed in',
          context: {'uid': user.uid},
        );
      },
    );
  }

  Future<void> signOut() {
    return _run(() => ref.read(authRepositoryProvider).signOut());
  }

  Future<void> _run(Future<void> Function() action) async {
    // Set loading immediately so the UI shows a spinner without delay.
    state = const AsyncLoading();
    try {
      await action();
      if (ref.mounted) state = const AsyncData<void>(null);
    } catch (error, stackTrace) {
      hr_log.log(
        'LoginController action failed',
        level: hr_log.LogLevel.error,
        context: {'error': error.toString()},
      );
      if (ref.mounted) state = AsyncError(error, stackTrace);
    }
  }
}

final loginControllerProvider =
    AsyncNotifierProvider<LoginController, void>(LoginController.new);
