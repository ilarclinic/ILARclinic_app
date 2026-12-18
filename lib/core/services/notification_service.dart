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
  static const String highPriorityChannelId = 'ilar_clinic_high_priority';
  static const String defaultChannelId = 'ilar_default_channel';

  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _localNotifs =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;
  bool _isMuted = false;
  String? _activeRole;
  String? _activeRecipientId;
  void Function(String route)? onNotificationRouteTap;
  StreamSubscription<String>? _tokenRefreshSub;

  bool get isMuted => _isMuted;
  String? get activeRole => _activeRole;
  String? get activeRecipientId => _activeRecipientId;

  void setActiveRecipient({String? role, String? recipientId}) {
    _activeRole = role;
    _activeRecipientId = recipientId;
  }

  /// Returns true only if an incoming FCM foreground message is intended for
  /// the currently active signed-in role/recipient on this device.
  @visibleForTesting
  bool shouldDisplayForegroundPush(Map<String, dynamic> data) {
    final activeRole = _activeRole;
    if (activeRole == null || activeRole.isEmpty) {
      return false;
    }

    final targetRole = data['recipientRole']?.toString().trim() ?? '';
    final targetId = data['recipientId']?.toString().trim() ?? '';

    if (targetRole.isNotEmpty) {
      if (activeRole == 'admin') {
        return true;
      }
      if (targetRole == 'all_staff') {
        return activeRole == 'doctor' || activeRole == 'receptionist';
      }
      if (targetRole != 'all' && targetRole != activeRole) {
        return false;
      }
    }

    if (targetId.isNotEmpty && targetId != 'all' && targetId != 'both') {
      final activeId = _activeRecipientId ?? '';
      if (activeRole == 'patient') {
        final cleanActive = activeId.replaceAll(RegExp(r'\D'), '');
        final cleanTarget = targetId.replaceAll(RegExp(r'\D'), '');
        if (cleanActive.isEmpty || cleanTarget.isEmpty) return false;
        if (cleanActive.length >= 10 && cleanTarget.length >= 10) {
          return cleanActive.substring(cleanActive.length - 10) ==
              cleanTarget.substring(cleanTarget.length - 10);
        }
        return cleanActive == cleanTarget;
      }
      if (activeRole == 'doctor') {
        final a = activeId.toLowerCase().trim();
        final t = targetId.toLowerCase().trim();
        if (a.isEmpty) return false;
        return a == t ||
            (a.contains('ramprasath') && t.contains('ramprasath')) ||
            (a.contains('anuradha') && t.contains('anuradha'));
      }
    }

    return true;
  }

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
          final payload = response.payload;
          if (payload != null && payload.startsWith('/')) {
            onNotificationRouteTap?.call(payload);
          }
        },
      );

      final androidPlugin =
          _localNotifs.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          highPriorityChannelId,
          'ILAR Clinic Alerts',
          description:
              'High-priority appointment, prescription, and clinic notifications.',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        ),
      );
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          defaultChannelId,
          'General Clinic Updates',
          description:
              'General clinic updates, reminders, and appointment notifications.',
          importance: Importance.defaultImportance,
          playSound: true,
        ),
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
        await messaging.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );

        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          if (!shouldDisplayForegroundPush(message.data)) {
            debugPrint(
              'Suppressed foreground FCM push for mismatched role: ${message.data['recipientRole']}',
            );
            return;
          }
          if (message.notification != null) {
            showLocalNotification(
              title: message.notification!.title ?? 'ILAR Clinic',
              body: message.notification!.body ?? '',
              priority: NotificationPriority.high,
            );
          }
        });

        FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
          final route = message.data['actionRoute']?.toString();
          if (route != null && route.isNotEmpty) {
            onNotificationRouteTap?.call(route);
          }
        });

        final initialMsg = await messaging.getInitialMessage();
        if (initialMsg != null) {
          final route = initialMsg.data['actionRoute']?.toString();
          if (route != null && route.isNotEmpty) {
            onNotificationRouteTap?.call(route);
          }
        }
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
    _activeRole = role;
    _activeRecipientId = recipientId;

    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }

    try {
      final normalizedRecipient = role == 'patient'
          ? (() {
              final d = recipientId.replaceAll(RegExp(r'\D'), '');
              return d.length >= 10 ? d.substring(d.length - 10) : d;
            })()
          : recipientId;

      Future<void> upsertToken(String token) async {
        await FirebaseFirestore.instance
            .collection(FirestoreCollections.fcmTokens)
            .doc(token)
            .set({
          'token': token,
          'role': role,
          'recipientId': normalizedRecipient,
          'platform': defaultTargetPlatform.name,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await upsertToken(token);
        debugPrint('Synced FCM token for $role:$normalizedRecipient');
      }

      await _tokenRefreshSub?.cancel();
      _tokenRefreshSub =
          FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
        upsertToken(newToken);
      });
    } catch (e) {
      debugPrint('syncFcmToken notice: $e');
    }
  }

  /// Clears device FCM registration, active role state, mute flag, and
  /// pending local notifications when signing out so a subsequent user on
  /// the same device never receives the previous user's notifications.
  Future<void> clearOnSignOut() async {
    _activeRole = null;
    _activeRecipientId = null;
    _isMuted = false;

    try {
      await _localNotifs.cancelAll();
    } catch (e) {
      debugPrint('cancelAll local notifications notice: $e');
    }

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
            .delete();
      }
    } catch (e) {
      debugPrint('clearOnSignOut fcm token notice: $e');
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
      isHigh ? highPriorityChannelId : defaultChannelId,
      isHigh ? 'ILAR Clinic Alerts' : 'General Clinic Updates',
      channelDescription:
          'Real-time notifications for ILAR Clinic appointments, call bell, and updates',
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
      isHigh ? highPriorityChannelId : defaultChannelId,
      isHigh ? 'ILAR Clinic Alerts' : 'General Clinic Updates',
      channelDescription:
          'Real-time notifications for ILAR Clinic appointments, call bell, and updates',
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
      try {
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
      } catch (exactErr) {
        debugPrint(
            'Exact alarm fallback to inexact for #$id: $exactErr');
        await _localNotifs.zonedSchedule(
          id,
          title,
          body,
          tzScheduled,
          notificationDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          payload: payload,
        );
      }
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
