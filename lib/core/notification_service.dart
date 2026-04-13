import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Healthbridge push notification service.
///
/// Architecture:
///   New message inserted in Supabase
///     → Database Webhook → send-notification Edge Function
///     → Edge Function reads recipient FCM token from push_tokens
///     → Firebase sends push to device
///     → NotificationService receives it here
///     → User taps → onSessionTap(sessionId, role) → GoRouter navigates
///
/// IMPORTANT: Notification payload never includes message content.
/// Only session_id + role are sent. The actual message is fetched
/// and decrypted inside the app after the user taps through.

typedef SessionTapCallback = void Function(String sessionId, String role);

class NotificationService {
  static final _messaging          = FirebaseMessaging.instance;
  static final _localNotifications = FlutterLocalNotificationsPlugin();

  static const _channelId   = 'healthbridge_messages';
  static const _channelName = 'Messages';

  // ── Must be called before runApp() ──────────────────────────

  static Future<void> registerBackgroundHandler(
    Future<void> Function(RemoteMessage) handler,
  ) async {
    FirebaseMessaging.onBackgroundMessage(handler);
  }

  // ── Call in main() after Firebase.initializeApp() ────────────

  static Future<void> initialize({
    required SessionTapCallback onSessionTap,
  }) async {
    // Request permission (shows system dialog on iOS)
    await _messaging.requestPermission(
      alert: true, badge: true, sound: true, provisional: false,
    );

    // Create Android notification channel
    const channel = AndroidNotificationChannel(
      _channelId, _channelName,
      description: 'Incoming messages from patients and providers',
      importance:  Importance.high,
    );
    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    // Initialize local notifications plugin
    await _localNotifications.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS:     DarwinInitializationSettings(),
      ),
      onDidReceiveNotificationResponse: (details) {
        _handlePayload(details.payload, onSessionTap);
      },
    );

    // Foreground messages — show as local notification
    FirebaseMessaging.onMessage.listen((message) {
      _showLocal(message, onSessionTap);
    });

    // Background tap — app was minimised, user tapped notification
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      final sessionId = message.data['session_id'] as String?;
      final role      = (message.data['role'] as String?) ?? 'patient';
      if (sessionId != null) onSessionTap(sessionId, role);
    });

    // Cold start — app was fully closed, user tapped notification
    final initial = await _messaging.getInitialMessage();
    if (initial != null) {
      final sessionId = initial.data['session_id'] as String?;
      final role      = (initial.data['role'] as String?) ?? 'patient';
      if (sessionId != null) {
        // Delay so GoRouter finishes initialising before we navigate
        Future.delayed(const Duration(milliseconds: 600), () {
          onSessionTap(sessionId, role);
        });
      }
    }
  }

  // ── Call after provider logs in ──────────────────────────────

  static Future<void> registerProviderToken({required String userId}) async {
    final token = await _messaging.getToken();
    if (token == null) return;

    await Supabase.instance.client.from('push_tokens').upsert({
      'user_id':    userId,
      'token':      token,
      'platform':   'android', // replace with dart:io Platform check if needed
      'updated_at': DateTime.now().toIso8601String(),
    }, onConflict: 'user_id');

    // Re-register if Firebase issues a new token
    _messaging.onTokenRefresh.listen((newToken) async {
      await Supabase.instance.client.from('push_tokens').upsert({
        'user_id':    userId,
        'token':      newToken,
        'platform':   'android',
        'updated_at': DateTime.now().toIso8601String(),
      }, onConflict: 'user_id');
    });
  }

  static Future<void> unregisterToken(String userId) async {
    await Supabase.instance.client
        .from('push_tokens')
        .delete()
        .eq('user_id', userId);
  }

  // ── Internal ─────────────────────────────────────────────────

  static void _showLocal(RemoteMessage message, SessionTapCallback onTap) {
    final notification = message.notification;
    if (notification == null) return;

    final sessionId = message.data['session_id'] as String?;
    final role      = (message.data['role'] as String?) ?? 'patient';
    final payload   = sessionId != null ? '$sessionId|$role' : null;

    _localNotifications.show(
      notification.hashCode,
      notification.title ?? 'Healthbridge',
      notification.body  ?? 'New message',
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId, _channelName,
          importance: Importance.high,
          priority:   Priority.high,
          // No message content — E2E encryption preserved
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      payload: payload,
    );
  }

  static void _handlePayload(String? payload, SessionTapCallback onTap) {
    if (payload == null) return;
    final parts = payload.split('|');
    if (parts.length == 2) onTap(parts[0], parts[1]);
  }
}