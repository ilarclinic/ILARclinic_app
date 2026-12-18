import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'firestore_collections.dart';

/// Relays system-tray FCM push notifications through a Cloudflare Worker `/push/send`
/// endpoint so patients & staff receive alerts even when the app is killed (Spark plan $0).
class FcmPushRelayService {
  static const String _proxyUrl = String.fromEnvironment(
    'PUSH_PROXY_URL',
    defaultValue: 'https://push.ilarclinic.workers.dev/push/send',
  );

  static http.Client? _testClient;
  static Future<void> Function({
    required List<String> tokens,
    required String title,
    required String body,
    required Map<String, String> data,
  })? _testInterceptor;

  @visibleForTesting
  static void configureForTest({
    http.Client? client,
    Future<void> Function({
      required List<String> tokens,
      required String title,
      required String body,
      required Map<String, String> data,
    })? interceptor,
  }) {
    _testClient = client;
    _testInterceptor = interceptor;
  }

  @visibleForTesting
  static void resetTestConfig() {
    _testClient = null;
    _testInterceptor = null;
  }

  static String _last10Digits(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 10) return digits.substring(digits.length - 10);
    return digits;
  }

  /// Checks whether a stored `fcm_tokens` document matches the notification target.
  @visibleForTesting
  static bool matchesTokenRecipient({
    required String tokenRole,
    required String tokenRecipientId,
    required String targetRole,
    required String targetRecipientId,
  }) {
    final rToken = tokenRole.trim().toLowerCase();
    final rTarget = targetRole.trim().toLowerCase();
    if (rToken.isEmpty || rTarget.isEmpty) return false;

    if (rTarget == 'all') {
      // Broadcast to everyone
    } else if (rTarget == 'all_staff') {
      if (rToken != 'doctor' && rToken != 'receptionist') return false;
    } else if (rToken != rTarget) {
      return false;
    }

    final idTarget = targetRecipientId.trim();
    if (idTarget == 'all' || idTarget == 'both') {
      return true;
    }
    if (rToken == 'receptionist' || rToken == 'admin') {
      return true;
    }
    if (rToken == 'patient') {
      final a = _last10Digits(tokenRecipientId);
      final b = _last10Digits(idTarget);
      return a.isNotEmpty && b.isNotEmpty && a == b;
    }
    if (rToken == 'doctor') {
      final a = tokenRecipientId.toLowerCase().trim();
      final b = idTarget.toLowerCase().trim();
      if (a.isEmpty || b.isEmpty) return false;
      return a == b ||
          (a.contains('ramprasath') && b.contains('ramprasath')) ||
          (a.contains('anuradha') && b.contains('anuradha'));
    }
    return tokenRecipientId.trim() == idTarget;
  }

  /// Resolves matching device tokens from Firestore `fcm_tokens` and dispatches
  /// a background/killed-app FCM push via Cloudflare Worker.
  static Future<void> sendPushForNotification({
    required String recipientRole,
    required String recipientId,
    required String title,
    required String body,
    required String type,
    String? actionRoute,
    Map<String, dynamic>? data,
  }) async {
    try {
      final stringData = <String, String>{
        'recipientRole': recipientRole,
        'recipientId': recipientId,
        'type': type,
        if (actionRoute != null && actionRoute.isNotEmpty)
          'actionRoute': actionRoute,
        if (data != null)
          for (final entry in data.entries)
            if (entry.value != null) entry.key: entry.value.toString(),
      };

      if (_testInterceptor != null) {
        await _testInterceptor!(
          tokens: const ['test_token'],
          title: title,
          body: body,
          data: stringData,
        );
        return;
      }

      final tokensSnap = await FirebaseFirestore.instance
          .collection(FirestoreCollections.fcmTokens)
          .get();

      final matchedTokens = <String>[];
      for (final doc in tokensSnap.docs) {
        final d = doc.data();
        final token = d['token']?.toString().trim() ?? doc.id;
        final tRole = d['role']?.toString() ?? '';
        final tRecip = d['recipientId']?.toString() ?? '';
        if (token.isEmpty) continue;
        if (matchesTokenRecipient(
          tokenRole: tRole,
          tokenRecipientId: tRecip,
          targetRole: recipientRole,
          targetRecipientId: recipientId,
        )) {
          matchedTokens.add(token);
        }
      }

      if (matchedTokens.isEmpty) return;

      await postToPushWorker(
        tokens: matchedTokens,
        title: title,
        body: body,
        data: stringData,
      );
    } catch (e) {
      debugPrint('FcmPushRelayService.sendPushForNotification notice: $e');
    }
  }

  @visibleForTesting
  static Future<bool> postToPushWorker({
    required List<String> tokens,
    required String title,
    required String body,
    required Map<String, String> data,
  }) async {
    if (tokens.isEmpty) return true;
    final client = _testClient ?? http.Client();
    final shouldClose = _testClient == null;

    try {
      final res = await client.post(
        Uri.parse(_proxyUrl),
        headers: const {
          'content-type': 'application/json; charset=utf-8',
          'accept': 'application/json',
        },
        body: jsonEncode({
          'tokens': tokens,
          'title': title,
          'body': body,
          'data': data,
        }),
      );

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) {
          final stale = decoded['unregisteredTokens'];
          if (stale is List && stale.isNotEmpty) {
            for (final t in stale) {
              try {
                await FirebaseFirestore.instance
                    .collection(FirestoreCollections.fcmTokens)
                    .doc(t.toString())
                    .delete();
              } catch (_) {}
            }
          }
        }
        return true;
      }
      debugPrint('Push worker returned ${res.statusCode}: ${res.body}');
      return false;
    } catch (e) {
      debugPrint('postToPushWorker notice: $e');
      return false;
    } finally {
      if (shouldClose) client.close();
    }
  }
}
