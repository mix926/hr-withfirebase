import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'utils/logger.dart';

/// Global Firebase service singletons exposed as read-only [Provider]s.
///
/// Repositories and data sources must depend on these providers instead of
/// calling `FirebaseAuth.instance` / `FirebaseFirestore.instance` directly,
/// which keeps them testable via provider overrides.
final firebaseAuthProvider = Provider<FirebaseAuth>(
  (ref) => FirebaseAuth.instance,
);

final firestoreProvider = Provider<FirebaseFirestore>((ref) {
  final db = FirebaseFirestore.instance;

  // FIX: on the web platform, Firestore settings may only be mutated before
  // the first Firestore call.  If anything has already used the instance
  // (e.g. a hot-restart in debug mode, or multiple provider reads), setting
  // `db.settings` throws:
  //   "FirebaseError: Firestore has already been started and its settings can
  //    no longer be changed."
  // Wrapping in try/catch makes the provider safe on web and on hot-restart.
  try {
    db.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
  } catch (e) {
    log(
      'Firestore settings already applied — skipping (safe on web / hot-restart)',
      level: LogLevel.info,
      context: {'error': e.toString()},
    );
  }

  return db;
});
