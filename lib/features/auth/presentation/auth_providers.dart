import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase_providers.dart';
import '../../../core/utils/crashlytics_service.dart';
import '../../../core/utils/logger.dart' as hr_log;
import '../data/firebase_auth_repository.dart';
import '../domain/auth_repository.dart';
import '../domain/user.dart';

/// Dependency-injected repository implementation (read-only service).
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return FirebaseAuthRepository(
    ref.watch(firebaseAuthProvider),
    ref.watch(firestoreProvider),
  );
});

/// Session bootstrapping: a [StreamProvider] listening to
/// `authStateChanges()` and resolving the active profile, session token
/// and authorized security scopes.
final sessionProvider =
    StreamProvider<AuthenticatedUser?>((ref) {
  return ref.watch(authRepositoryProvider).watchSession().map((user) {
    // Attach the uid to Crashlytics so reports are identifiable.
    if (user != null) {
      setCrashlyticsUser(user.uid);
    }
    return user;
  });
});

/// The currently authenticated profile, or `null` while signed out.
final currentUserProvider = Provider<AuthenticatedUser?>((ref) {
  return ref.watch(sessionProvider).value;
});

/// Whether the auth session is still being resolved on cold start.
final isAuthenticatingProvider = Provider<bool>((ref) {
  return ref.watch(sessionProvider).isLoading;
});

/// Sign-in form state.
class LoginController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<void> signIn({required String email, required String password}) {
    return _run(
      () async {
        final user = await ref
            .read(authRepositoryProvider)
            .signIn(email: email.trim(), password: password);
        hr_log.log('user signed in', context: {'uid': user.uid});
      },
    );
  }

  Future<void> signOut() {
    return _run(() => ref.read(authRepositoryProvider).signOut());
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

final loginControllerProvider =
    AsyncNotifierProvider<LoginController, void>(LoginController.new);
