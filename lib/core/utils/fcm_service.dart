import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'logger.dart';

// ── Background message handler ────────────────────────────────────────────────
// Must be a top-level function (not a closure or instance method) because
// FCM invokes it in an isolated background isolate.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Firebase is already initialized in the isolate by the time this runs.
  log(
    'FCM background message received',
    level: LogLevel.info,
    context: {
      'messageId': message.messageId ?? '',
      'title': message.notification?.title ?? '',
      'body': message.notification?.body ?? '',
      'data': message.data.toString(),
    },
  );
  // If you need to show a local notification here (e.g. via
  // flutter_local_notifications), do it here. For now we just log it
  // so the event is visible in Crashlytics / Cloud Logging.
}

/// Initializes FCM, registers the background handler, requests permission on
/// iOS/macOS/web, and wires up foreground + token-refresh listeners.
///
/// Call once from [main] after [Firebase.initializeApp].
Future<void> initFCM() async {
  // Register the background isolate handler before anything else.
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  final messaging = FirebaseMessaging.instance;

  // Request permission (required on Apple platforms; a no-op on Android).
  final settings = await messaging.requestPermission(
    alert: true,
    badge: true,
    sound: true,
    provisional: false,
  );
  log(
    'FCM permission status',
    level: LogLevel.info,
    context: {'status': settings.authorizationStatus.name},
  );

  // Register for APNs / FCM and get the current registration token.
  // firebase_messaging >=17 uses register() + onRegistered.
  messaging.onRegistered.listen((token) {
    log(
      'FCM device registered',
      level: LogLevel.info,
      context: {'token': token},
    );
    // TODO: persist token to Firestore: users/{uid}.fcmToken = token
  });

  // Trigger initial registration.
  await messaging.register();

  // Foreground messages — the app is open and in the foreground.
  FirebaseMessaging.onMessage.listen((RemoteMessage message) {
    log(
      'FCM foreground message',
      level: LogLevel.info,
      context: {
        'messageId': message.messageId ?? '',
        'title': message.notification?.title ?? '',
        'body': message.notification?.body ?? '',
        'data': message.data.toString(),
      },
    );
    // The in-app notification list in the notifications feature already
    // streams from Firestore, so the UI updates automatically.
    // For a system-level heads-up banner in the foreground you would use
    // flutter_local_notifications here.
  });

  // Message-opened-app — user tapped a notification while app was in background.
  FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
    log(
      'FCM notification tapped (background → foreground)',
      level: LogLevel.info,
      context: {
        'messageId': message.messageId ?? '',
        'data': message.data.toString(),
      },
    );
    // TODO: use message.data['route'] to deep-link the user to the right screen.
  });

  // Check if the app was launched from a terminated state via a notification.
  final initialMessage = await messaging.getInitialMessage();
  if (initialMessage != null) {
    log(
      'App launched from FCM notification (terminated state)',
      level: LogLevel.info,
      context: {
        'messageId': initialMessage.messageId ?? '',
        'data': initialMessage.data.toString(),
      },
    );
  }
}

/// Riverpod provider that exposes [FirebaseMessaging.instance] for use in
/// repositories or notifiers that need to read/refresh the FCM token.
final firebaseMessagingProvider = Provider<FirebaseMessaging>(
  (_) => FirebaseMessaging.instance,
);
