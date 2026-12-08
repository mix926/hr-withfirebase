import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  // Enable offline persistence with a 100 MB cache (default is 40 MB).
  // This lets the app read and write Firestore data while offline; writes
  // are queued and synced automatically when connectivity is restored.
  db.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  return db;
});
