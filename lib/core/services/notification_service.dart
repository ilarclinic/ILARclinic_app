import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/notification_item_rx.dart';
import '../services/firestore_collections.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('Handling FCM background message: ${message.messageId}');
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _localNotifs =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;
  bool _isMuted = false;

  bool get isMuted => _isMuted;

  void toggleMute(bool muted) {
    _isMuted = muted;
    debugPrint('Staff notifications mute toggled: $_isMuted');
  }

  /// Initialize Local Notifications & FCM background hooks
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      tz.initializeTimeZones();
    } catch (e) {
      debugPrint('Timezone initialization notice: $e');
    }

    // Android Initialization settings
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    // Windows / Linux / macOS (Darwin) initialization
    const darwinSettings = DarwinInitializationSettings();
    const linuxSettings = LinuxInitializationSettings(
      defaultActionName: 'Open notification',
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
      linux: linuxSettings,
    );

    try {
      await _localNotifs.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (response) {
          debugPrint('Notification clicked with payload: ${response.payload}');
        },
      );
    } catch (e) {
      debugPrint('Local notifications initialize notice: $e');
    }

    // Configure FCM if on supported platform
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      try {
        FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
        final messaging = FirebaseMessaging.instance;
        await messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
          provisional: false,
        );

        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          if (message.notification != null) {
            showLocalNotification(
              title: message.notification!.title ?? 'ILAR Clinic',
              body: message.notification!.body ?? '',
              priority: NotificationPriority.high,
            );
          }
        });
      } catch (e) {
        debugPrint('FCM initialization notice: $e');
      }
    }

    _isInitialized = true;
  }

  /// Register / save FCM token into Firestore for targeting
  Future<void> syncFcmToken({
    required String role,
    required String recipientId,
  }) async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }

    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await FirebaseFirestore.instance
            .collection(FirestoreCollections.fcmTokens)
            .doc(token)
            .set({
          'token': token,
          'role': role,
          'recipientId': recipientId,
          'platform': defaultTargetPlatform.name,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        debugPrint('Synced FCM token for $role:$recipientId');
      }
    } catch (e) {
      debugPrint('syncFcmToken notice: $e');
    }
  }

  /// Shows an instant Local Notification banner with vibration and heads-up display.
  Future<void> showLocalNotification({
    required String title,
    required String body,
    NotificationPriority priority = NotificationPriority.normal,
    String? payload,
  }) async {
    if (_isMuted) {
      debugPrint('Notification suppressed (staff muted): $title');
      return;
    }

    final isHigh = priority == NotificationPriority.high ||
        priority == NotificationPriority.critical;

    // High Priority Channels (Call bell, New Booking) include heads-up and vibration
    final androidDetails = AndroidNotificationDetails(
      isHigh ? 'ilar_high_priority_channel' : 'ilar_default_channel',
      isHigh ? 'High Priority Clinic Alerts' : 'General Clinic Updates',
      channelDescription:
          'Real-time notifications for ILAR Clinic appointments, call bell, and reports',
      importance: isHigh ? Importance.max : Importance.defaultImportance,
      priority: isHigh ? Priority.high : Priority.defaultPriority,
      showWhen: true,
      enableVibration: isHigh,
      playSound: true,
      icon: '@mipmap/ic_launcher',
    );

    final notificationDetails = NotificationDetails(
      android: androidDetails,
    );

    try {
      await _localNotifs.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title,
        body,
        notificationDetails,
        payload: payload,
      );
    } catch (e) {
      debugPrint('showLocalNotification notice: $e');
    }
  }

  /// Schedules a future notification at [scheduledDate] using zonedSchedule.
  Future<void> scheduleLocalNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    NotificationPriority priority = NotificationPriority.normal,
    String? payload,
  }) async {
    if (_isMuted) return;

    final now = DateTime.now();
    if (scheduledDate.isBefore(now)) return;

    final isHigh = priority == NotificationPriority.high ||
        priority == NotificationPriority.critical;

    final androidDetails = AndroidNotificationDetails(
      isHigh ? 'ilar_high_priority_channel' : 'ilar_default_channel',
      isHigh ? 'High Priority Clinic Alerts' : 'General Clinic Updates',
      channelDescription:
          'Real-time notifications for ILAR Clinic appointments, call bell, and reports',
      importance: isHigh ? Importance.max : Importance.defaultImportance,
      priority: isHigh ? Priority.high : Priority.defaultPriority,
      showWhen: true,
      enableVibration: isHigh,
      playSound: true,
      icon: '@mipmap/ic_launcher',
    );

    final notificationDetails = NotificationDetails(android: androidDetails);

    try {
      final tzScheduled = tz.TZDateTime.from(scheduledDate, tz.local);
      await _localNotifs.zonedSchedule(
        id,
        title,
        body,
        tzScheduled,
        notificationDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: payload,
      );
      debugPrint('Scheduled reminder #$id for $scheduledDate');
    } catch (e) {
      debugPrint('scheduleLocalNotification notice: $e');
    }
  }

  /// Cancels a specific local notification by id.
  Future<void> cancelLocalNotification(int id) async {
    try {
      await _localNotifs.cancel(id);
      debugPrint('Cancelled notification #$id');
    } catch (e) {
      debugPrint('cancelLocalNotification notice: $e');
    }
  }
}
