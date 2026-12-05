import 'package:firebase_auth/firebase_auth.dart';

/// Framework-free, typed domain failures.
///
/// The data layer maps every [FirebaseException] / [FirebaseAuthException]
/// into one of these types so that presentation code never depends on
/// Firebase error codes.
sealed class Failure implements Exception {
  const Failure(this.message, {this.code});

  /// Human readable description safe to show in the UI.
  final String message;

  /// Original platform error code, for logging only.
  final String? code;

  @override
  String toString() => '$runtimeType($code): $message';
}

/// The signed-in user lacks permission for the operation (Firestore
/// `permission-denied` or security rule rejection).
class PermissionDeniedFailure extends Failure {
  PermissionDeniedFailure([String? code])
      : super('You do not have permission to perform this action.',
            code: code);
}

/// The backend is currently unreachable (network outage or Firestore
/// `unavailable`).
class UnavailableFailure extends Failure {
  UnavailableFailure([String? code])
      : super('The service is temporarily unavailable. Please try again.',
            code: code);
}

/// No valid authentication session; the user must sign in again.
class UnauthenticatedFailure extends Failure {
  UnauthenticatedFailure([String? code])
      : super('Your session has expired. Please sign in again.', code: code);
}

/// The requested document does not exist.
class NotFoundFailure extends Failure {
  NotFoundFailure([String? code])
      : super('The requested record was not found.', code: code);
}

/// Invalid input rejected before reaching the backend.
class ValidationFailure extends Failure {
  const ValidationFailure(super.message, {super.code});
}

/// Anything unexpected.
class UnknownFailure extends Failure {
  const UnknownFailure(super.message, {super.code});
}

/// Centralized Firebase error interception.
///
/// Repositories wrap every backend call in [mapFirebaseError] so standard
/// codes (`permission-denied`, `unavailable`, `unauthenticated`, ...)
/// become typed domain failures the UI can react to.
Failure mapFirebaseError(Object error, {StackTrace? stackTrace}) {
  switch (error) {
    case FirebaseAuthException e:
      return switch (e.code) {
        'invalid-email' ||
        'wrong-password' ||
        'user-not-found' ||
        'invalid-credential' =>
          ValidationFailure(e.message ?? 'Invalid email or password.',
              code: e.code),
        'network-request-failed' => UnavailableFailure(e.code),
        'too-many-requests' => UnavailableFailure(e.code),
        _ => UnknownFailure(e.message ?? 'Authentication failed.',
            code: e.code),
      };
    case FirebaseException e:
      return switch (e.code) {
        'permission-denied' => PermissionDeniedFailure(e.code),
        'unavailable' => UnavailableFailure(e.code),
        'unauthenticated' => UnauthenticatedFailure(e.code),
        'not-found' => NotFoundFailure(e.code),
        'already-exists' =>
          ValidationFailure('Record already exists.', code: e.code),
        _ => UnknownFailure(e.message ?? 'Firestore operation failed.',
            code: e.code),
      };
    default:
      return UnknownFailure(error.toString());
  }
}
