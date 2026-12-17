import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/utils/crashlytics_service.dart';
import 'core/utils/fcm_service.dart';
import 'core/utils/logger.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── Flutter framework error handler ───────────────────────────────────────
  // Catches widget build errors, layout overflows, etc.  Registered before
  // Firebase so we capture any Firebase-init errors too.
  final originalFlutterOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    log(
      'Flutter framework error',
      level: LogLevel.error,
      context: {
        'exception': details.exceptionAsString(),
        'library':   details.library ?? '',
        'summary':   details.summary.toStringDeep(),
      },
    );
    originalFlutterOnError?.call(details);
  };

  // ── Platform dispatcher: catch errors in async code outside Flutter zone ──
  // FIX: original code only set this inside initCrashlytics(), which skips it
  // in debug mode.  We set a debug-safe handler here unconditionally so async
  // errors are always visible during development.
  PlatformDispatcher.instance.onError = (error, stack) {
    log(
      'Unhandled platform/async error',
      level: LogLevel.error,
      context: {'error': error.toString()},
    );
    // Let Crashlytics handle it in non-debug builds (initCrashlytics sets its
    // own handler which runs after this one via the chain).
    return true;
  };

  // ── Firebase core ─────────────────────────────────────────────────────────
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (error, stackTrace) {
    log(
      'Firebase.initializeApp failed — app will run without Firebase',
      level: LogLevel.error,
      context: {
        'error': error.toString(),
        'stack': stackTrace.toString(),
      },
    );
    // Run the app anyway so the UI is visible (login screen will surface the
    // error when the user tries to sign in).
    _runApp();
    return;
  }

  // ── Crashlytics ───────────────────────────────────────────────────────────
  // FIX: wrapped individually so an FCM failure doesn't skip Crashlytics.
  try {
    await initCrashlytics();
  } catch (error, stackTrace) {
    log(
      'initCrashlytics failed (non-fatal)',
      level: LogLevel.warning,
      context: {
        'error': error.toString(),
        'stack': stackTrace.toString(),
      },
    );
  }

  // ── FCM ───────────────────────────────────────────────────────────────────
  // FIX: wrapped individually so a Crashlytics failure doesn't skip FCM, and
  // vice-versa.  Web doesn't support some FCM APIs; errors are silenced here
  // so the app starts normally on all platforms.
  try {
    await initFCM();
  } catch (error, stackTrace) {
    log(
      'initFCM failed (non-fatal) — push notifications disabled',
      level: LogLevel.warning,
      context: {
        'error': error.toString(),
        'stack': stackTrace.toString(),
        'platform': kIsWeb ? 'web' : 'native',
      },
    );
  }

  _runApp();
}

void _runApp() {
  runApp(
    ProviderScope(
      observers: [StateLoggerObserver()],
      child: const HRApp(),
    ),
  );
}
