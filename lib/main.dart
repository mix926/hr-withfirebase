import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/utils/crashlytics_service.dart';
import 'core/utils/fcm_service.dart';
import 'core/utils/logger.dart';
import 'firebase_options.dart';

/// Runtime entry point: initializes bindings and Firebase, mounts the
/// root [ProviderScope] with the global [StateLoggerObserver].
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Catch all Flutter framework errors (widget build errors, layout
  // overflows, etc.) and route them through our logger so they appear
  // in the log stream even in release builds.
  final originalOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    log(
      'Flutter framework error',
      level: LogLevel.error,
      context: {
        'exception': details.exceptionAsString(),
        'library': details.library ?? '',
        'summary': details.summary.toStringDeep(),
      },
    );
    originalOnError?.call(details);
  };

  try {
    // Uses the generated firebase_options.dart which bundles the correct
    // per-platform FirebaseOptions. This avoids relying solely on the
    // native plist / google-services.json lookup and ensures the same
    // project is used on web and all mobile targets.
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // Initialize Crashlytics first so subsequent errors are captured.
    await initCrashlytics();

    // Initialize FCM — requests permission on iOS and sets up listeners.
    await initFCM();
  } catch (error, stackTrace) {
    log('Firebase initialization failed', level: LogLevel.error, context: {
      'error': error.toString(),
      'stack': stackTrace.toString(),
    });
  }

  runApp(
    ProviderScope(
      observers: [StateLoggerObserver()],
      child: const HRApp(),
    ),
  );
}
