import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/utils/logger.dart';

/// Runtime entry point: initializes bindings and Firebase, mounts the
/// root [ProviderScope] with the global [StateLoggerObserver].
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // Uses the platform Firebase configuration (google-services.json /
    // GoogleService-Info.plist). Run `flutterfire configure` to generate
    // firebase_options.dart if you prefer bundling options in Dart.
    await Firebase.initializeApp();
  } catch (error) {
    log('Firebase initialization failed', level: LogLevel.error, context: {
      'error': error.toString(),
    });
  }

  runApp(
    ProviderScope(
      observers: [StateLoggerObserver()],
      child: const HRApp(),
    ),
  );
}
