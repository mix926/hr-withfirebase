import 'dart:async';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import 'logger.dart';

/// Initializes Firebase Crashlytics and wires it into the Flutter and
/// platform error pipelines.
///
/// Call once from [main], after [Firebase.initializeApp], before [runApp].
Future<void> initCrashlytics() async {
  // Disable Crashlytics in debug mode so test crashes don't pollute the
  // production dashboard. Enable it in profile/release.
  final enabled = !kDebugMode;
  await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(enabled);

  if (!enabled) {
    log('Crashlytics disabled in debug mode', level: LogLevel.info);
    return;
  }

  // Route Flutter framework errors (widget build failures, etc.) to
  // Crashlytics in addition to the existing logger handler.
  final originalOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    FirebaseCrashlytics.instance.recordFlutterFatalError(details);
    originalOnError?.call(details);
  };

  // Catch errors in async code that runs outside of Flutter's zone.
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    log(
      'Unhandled platform error',
      level: LogLevel.error,
      context: {'error': error.toString()},
    );
    return true;
  };

  log('Crashlytics initialized (collection enabled)', level: LogLevel.info);
}

/// Attaches a [userId] to all subsequent Crashlytics reports so you can
/// look up crashes by employee uid.
Future<void> setCrashlyticsUser(String userId) async {
  if (kDebugMode) return;
  await FirebaseCrashlytics.instance.setUserIdentifier(userId);
}

/// Logs a non-fatal exception to Crashlytics with optional key-value context.
void recordNonFatalError(
  Object error,
  StackTrace stackTrace, {
  Map<String, String>? context,
}) {
  if (kDebugMode) {
    log('Non-fatal error (debug)', level: LogLevel.warning, context: {
      'error': error.toString(),
      ...?context,
    });
    return;
  }

  if (context != null) {
    for (final entry in context.entries) {
      FirebaseCrashlytics.instance.setCustomKey(entry.key, entry.value);
    }
  }
  FirebaseCrashlytics.instance.recordError(error, stackTrace, fatal: false);
}
