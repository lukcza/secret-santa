import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Handles FCM token management and foreground message listening.
///
/// Push notification sending is handled server-side (Cloud Functions).
/// This service only:
/// 1. Requests notification permissions
/// 2. Saves the FCM token to Firestore
/// 3. Listens for foreground messages (for future local notification display)
class PushNotificationService {
  final FirebaseMessaging _messaging;
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  PushNotificationService({
    required FirebaseMessaging messaging,
    required FirebaseAuth auth,
    required FirebaseFirestore firestore,
  })  : _messaging = messaging,
        _auth = auth,
        _firestore = firestore;

  /// Initialize FCM: request permissions, get token, save to Firestore.
  Future<void> initialize() async {
    // Request permission (required for iOS, Android 13+)
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      debugPrint('FCM: User denied notification permissions');
      return;
    }

    // Get and save FCM token
    final token = await _messaging.getToken();
    if (token != null) {
      debugPrint('FCM Token: $token');
      await _saveToken(token);
    }

    // Listen for token refresh
    _messaging.onTokenRefresh.listen(_saveToken);

    // Handle foreground messages
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // Handle notification tap when app is in background/terminated
    FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

    // Check if app was opened from a notification (cold start)
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      _handleNotificationTap(initialMessage);
    }
  }

  Future<void> _saveToken(String token) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return;

    await _firestore.collection('users').doc(userId).update({
      'fcmToken': token,
    });
    debugPrint('FCM: Token saved for user $userId');
  }

  void _handleForegroundMessage(RemoteMessage message) {
    debugPrint('FCM: Foreground message received: ${message.messageId}');
    // In-app notifications are handled by Firestore stream,
    // so we don't need to show a local notification here.
    // The NotificationBloc will pick up the new document automatically.
  }

  void _handleNotificationTap(RemoteMessage message) {
    debugPrint('FCM: Notification tapped: ${message.data}');
    // Navigation is handled by the GoRouter when the app starts.
    // The groupId from message.data can be used for deep linking.
    // This will be wired up once deep link handling is implemented.
  }
}
