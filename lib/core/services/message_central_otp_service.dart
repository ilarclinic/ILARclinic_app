import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class OtpSendResult {
  final bool success;
  final String? verificationId;
  final int timeoutSeconds;
  final String? errorMessage;

  const OtpSendResult({
    required this.success,
    this.verificationId,
    this.timeoutSeconds = 60,
    this.errorMessage,
  });
}

class OtpVerifyResult {
  final bool success;
  final int? responseCode;
  final String? verificationStatus;
  final String? errorMessage;

  const OtpVerifyResult({
    required this.success,
    this.responseCode,
    this.verificationStatus,
    this.errorMessage,
  });
}

/// Handles OTP SMS dispatch & verification via Message Central VerifyNow
/// on the Firebase Spark plan (no Firebase Cloud Functions / Blaze required).
///
/// Supports two modes:
/// 1. Public Release Proxy Mode (Recommended): pass `--dart-define=MC_PROXY_URL=https://...workers.dev`
///    so Message Central credentials stay securely on your Cloudflare Worker.
/// 2. Direct Dev Mode: pass `--dart-define=MC_CUSTOMER_ID=... --dart-define=MC_KEY=... --dart-define=MC_EMAIL=...`
///    for closed testing without committing secrets into source files.
class MessageCentralOtpService {
  static const String defaultPublicProxyUrl =
      'https://messagecentral.ilarclinic.workers.dev';
  static const String _defaultProxyUrl = String.fromEnvironment('MC_PROXY_URL');
  static const String _defaultCustomerId = String.fromEnvironment(
    'MC_CUSTOMER_ID',
  );
  static const String _defaultKey = String.fromEnvironment('MC_KEY');
  static const String _defaultEmail = String.fromEnvironment('MC_EMAIL');
  static const String _baseUrl = 'https://cpaas.messagecentral.com';

  final http.Client _client;
  final String proxyUrl;
  final String customerId;
  final String base64Key;
  final String email;

  String? _cachedAuthToken;
  DateTime? _cachedTokenExpiresAt;

  MessageCentralOtpService({
    http.Client? client,
    String? proxyUrl,
    String? customerId,
    String? base64Key,
    String? email,
  })  : _client = client ?? http.Client(),
        customerId = (customerId ?? _defaultCustomerId).trim(),
        base64Key = (base64Key ?? _defaultKey).trim(),
        email = (email ?? _defaultEmail).trim(),
        proxyUrl = _resolveProxyUrl(
          explicitProxyUrl: proxyUrl,
          explicitCustomerId: customerId,
        );

  static String _resolveProxyUrl({
    String? explicitProxyUrl,
    String? explicitCustomerId,
  }) {
    if (explicitProxyUrl != null) {
      return explicitProxyUrl.trim().replaceAll(RegExp(r'/+$'), '');
    }
    final envProxy = _defaultProxyUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (envProxy.isNotEmpty) return envProxy;
    final hasDirectCreds =
        (explicitCustomerId ?? _defaultCustomerId).trim().isNotEmpty;
    if (hasDirectCreds) return '';
    return defaultPublicProxyUrl;
  }

  bool get usesProxy => proxyUrl.isNotEmpty;

  bool get isConfigured =>
      usesProxy || (customerId.isNotEmpty && base64Key.isNotEmpty);

  /// Extracts a clean 10-digit Indian mobile number from raw input.
  static String normalizeMobile10(String rawPhone) {
    final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 10 && digits.startsWith('91')) {
      return digits.substring(digits.length - 10);
    }
    if (digits.length > 10) {
      return digits.substring(digits.length - 10);
    }
    return digits;
  }

  Future<OtpSendResult> sendOtp({
    required String rawPhone,
    String countryCode = '91',
    int otpLength = 6,
  }) async {
    final mobile10 = normalizeMobile10(rawPhone);
    if (mobile10.length != 10) {
      return const OtpSendResult(
        success: false,
        errorMessage: 'Please enter a valid 10-digit mobile number.',
      );
    }

    if (!isConfigured) {
      return const OtpSendResult(
        success: false,
        errorMessage:
            'OTP SMS service is not configured. Set MC_PROXY_URL or Message Central credentials.',
      );
    }

    try {
      if (usesProxy) {
        return await _sendViaProxy(
          mobile10: mobile10,
          countryCode: countryCode,
          otpLength: otpLength,
        );
      }
      return await _sendDirect(
        mobile10: mobile10,
        countryCode: countryCode,
        otpLength: otpLength,
      );
    } catch (e) {
      debugPrint('MessageCentralOtpService.sendOtp error: $e');
      return const OtpSendResult(
        success: false,
        errorMessage: 'Network error while sending OTP. Please try again.',
      );
    }
  }

  Future<OtpVerifyResult> verifyOtp({
    required String verificationId,
    required String otp,
    String? rawPhone,
  }) async {
    final cleanId = verificationId.trim();
    final cleanCode = otp.trim();
    final mobile10 = rawPhone != null ? normalizeMobile10(rawPhone) : '';
    if (cleanId.isEmpty) {
      return const OtpVerifyResult(
        success: false,
        errorMessage: 'OTP session missing. Please tap Resend OTP.',
      );
    }
    if (cleanCode.length < 4) {
      return const OtpVerifyResult(
        success: false,
        errorMessage: 'Please enter the complete OTP.',
      );
    }
    if (!isConfigured) {
      return const OtpVerifyResult(
        success: false,
        errorMessage:
            'OTP SMS service is not configured. Set MC_PROXY_URL or provider credentials.',
      );
    }

    try {
      if (usesProxy) {
        return await _verifyViaProxy(
          verificationId: cleanId,
          code: cleanCode,
          mobile10: mobile10,
        );
      }
      return await _verifyDirect(
        verificationId: cleanId,
        code: cleanCode,
      );
    } catch (e) {
      debugPrint('MessageCentralOtpService.verifyOtp error: $e');
      return const OtpVerifyResult(
        success: false,
        errorMessage: 'Unable to verify OTP right now. Please try again.',
      );
    }
  }

  Future<OtpSendResult> _sendViaProxy({
    required String mobile10,
    required String countryCode,
    required int otpLength,
  }) async {
    final response = await _client
        .post(
          Uri.parse('$proxyUrl/otp/send'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'countryCode': countryCode,
            'mobileNumber': mobile10,
            'otpLength': otpLength,
          }),
        )
        .timeout(const Duration(seconds: 20));

    final body = _decodeJsonMap(response.body);
    if (response.statusCode == 200 && body['success'] == true) {
      final verId = body['verificationId']?.toString() ?? '';
      if (verId.isNotEmpty) {
        return OtpSendResult(
          success: true,
          verificationId: verId,
          timeoutSeconds: (body['timeout'] as num?)?.toInt() ?? 60,
        );
      }
    }

    final code = (body['responseCode'] as num?)?.toInt() ?? response.statusCode;
    return OtpSendResult(
      success: false,
      errorMessage:
          body['errorMessage'] as String? ?? _mapResponseError(code),
    );
  }

  Future<OtpVerifyResult> _verifyViaProxy({
    required String verificationId,
    required String code,
    String mobile10 = '',
  }) async {
    final response = await _client
        .post(
          Uri.parse('$proxyUrl/otp/verify'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            if (mobile10.isNotEmpty) 'mobileNumber': mobile10,
            'verificationId': verificationId,
            'code': code,
          }),
        )
        .timeout(const Duration(seconds: 20));

    final body = _decodeJsonMap(response.body);
    final status = body['verificationStatus'] as String?;
    final respCode = (body['responseCode'] as num?)?.toInt();

    if (response.statusCode == 200 &&
        body['success'] == true &&
        status == 'VERIFICATION_COMPLETED') {
      return OtpVerifyResult(
        success: true,
        responseCode: respCode ?? 200,
        verificationStatus: status,
      );
    }

    return OtpVerifyResult(
      success: false,
      responseCode: respCode ?? response.statusCode,
      verificationStatus: status,
      errorMessage:
          body['errorMessage'] as String? ??
          _mapResponseError(respCode ?? response.statusCode),
    );
  }

  Future<OtpSendResult> _sendDirect({
    required String mobile10,
    required String countryCode,
    required int otpLength,
  }) async {
    final uri = Uri.parse('$_baseUrl/verification/v3/send').replace(
      queryParameters: {
        'countryCode': countryCode,
        'flowType': 'SMS',
        'otpLength': otpLength.toString(),
        'mobileNumber': mobile10,
      },
    );

    http.Response response = await _postWithAuthRetry(uri);
    final body = _decodeJsonMap(response.body);
    final responseCode =
        (body['responseCode'] as num?)?.toInt() ?? response.statusCode;
    final data = body['data'] is Map
        ? Map<String, dynamic>.from(body['data'] as Map)
        : const <String, dynamic>{};

    if (response.statusCode == 200 && responseCode == 200) {
      final verId = data['verificationId']?.toString() ?? '';
      if (verId.isNotEmpty) {
        final timeout = int.tryParse(data['timeout']?.toString() ?? '') ?? 60;
        return OtpSendResult(
          success: true,
          verificationId: verId,
          timeoutSeconds: timeout,
        );
      }
    }

    return OtpSendResult(
      success: false,
      errorMessage:
          data['errorMessage'] as String? ?? _mapResponseError(responseCode),
    );
  }

  Future<OtpVerifyResult> _verifyDirect({
    required String verificationId,
    required String code,
  }) async {
    final uri = Uri.parse('$_baseUrl/verification/v3/validateOtp').replace(
      queryParameters: {
        'verificationId': verificationId,
        'code': code,
      },
    );

    final response = await _getWithAuthRetry(uri);
    final body = _decodeJsonMap(response.body);
    final data = body['data'] is Map
        ? Map<String, dynamic>.from(body['data'] as Map)
        : const <String, dynamic>{};
    final topCode = (body['responseCode'] as num?)?.toInt();
    final innerCode = int.tryParse(data['responseCode']?.toString() ?? '');
    final effectiveCode = innerCode ?? topCode ?? response.statusCode;
    final status = data['verificationStatus'] as String?;

    if (response.statusCode == 200 &&
        topCode == 200 &&
        status == 'VERIFICATION_COMPLETED') {
      return OtpVerifyResult(
        success: true,
        responseCode: effectiveCode,
        verificationStatus: status,
      );
    }

    return OtpVerifyResult(
      success: false,
      responseCode: effectiveCode,
      verificationStatus: status,
      errorMessage:
          data['errorMessage'] as String? ?? _mapResponseError(effectiveCode),
    );
  }

  Future<http.Response> _postWithAuthRetry(Uri uri) async {
    var token = await _getAuthToken();
    var response = await _client
        .post(uri, headers: {'authToken': token})
        .timeout(const Duration(seconds: 20));
    if (response.statusCode == 401) {
      token = await _getAuthToken(forceRefresh: true);
      response = await _client
          .post(uri, headers: {'authToken': token})
          .timeout(const Duration(seconds: 20));
    }
    return response;
  }

  Future<http.Response> _getWithAuthRetry(Uri uri) async {
    var token = await _getAuthToken();
    var response = await _client
        .get(uri, headers: {'authToken': token})
        .timeout(const Duration(seconds: 20));
    if (response.statusCode == 401) {
      token = await _getAuthToken(forceRefresh: true);
      response = await _client
          .get(uri, headers: {'authToken': token})
          .timeout(const Duration(seconds: 20));
    }
    return response;
  }

  Future<String> _getAuthToken({bool forceRefresh = false}) async {
    final now = DateTime.now();
    if (!forceRefresh &&
        _cachedAuthToken != null &&
        _cachedAuthToken!.isNotEmpty &&
        (_cachedTokenExpiresAt == null ||
            now.isBefore(
              _cachedTokenExpiresAt!.subtract(const Duration(minutes: 2)),
            ))) {
      return _cachedAuthToken!;
    }

    final uri = Uri.parse('$_baseUrl/auth/v1/authentication/token').replace(
      queryParameters: {
        'customerId': customerId,
        'key': base64Key,
        'scope': 'NEW',
        'country': '91',
        if (email.isNotEmpty) 'email': email,
      },
    );

    final response = await _client
        .get(uri, headers: const {'accept': '*/*'})
        .timeout(const Duration(seconds: 20));
    final body = _decodeJsonMap(response.body);
    final token = (body['token'] as String? ?? '').trim();

    if (response.statusCode != 200 || token.isEmpty) {
      throw StateError(
        'Message Central token request failed (${response.statusCode})',
      );
    }

    _cachedAuthToken = token;
    _cachedTokenExpiresAt = _decodeJwtExpiry(token);
    return token;
  }

  static DateTime? _decodeJwtExpiry(String jwt) {
    try {
      final parts = jwt.split('.');
      if (parts.length < 2) return null;
      final normalized = base64Url.normalize(parts[1]);
      final payload =
          jsonDecode(utf8.decode(base64Url.decode(normalized)))
              as Map<String, dynamic>;
      final expSeconds = (payload['exp'] as num?)?.toInt();
      if (expSeconds == null) return null;
      return DateTime.fromMillisecondsSinceEpoch(expSeconds * 1000);
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic> _decodeJsonMap(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
    return const {};
  }

  static String _mapResponseError(int? code) {
    switch (code) {
      case 400:
        return 'Invalid OTP request details.';
      case 501:
        return 'Invalid SMS gateway customer configuration.';
      case 505:
        return 'Invalid verification session. Please resend OTP.';
      case 506:
        return 'OTP already sent recently. Please check your SMS or wait a moment.';
      case 511:
        return 'Invalid country code.';
      case 702:
        return 'Incorrect OTP. Please try again.';
      case 703:
        return 'This OTP was already used. Please request a new one.';
      case 705:
        return 'OTP expired. Please tap Resend OTP.';
      case 800:
        return 'Too many OTP attempts. Please try again later.';
      case 700:
      default:
        return 'OTP verification failed. Please try again.';
    }
  }

  @visibleForTesting
  void clearCachedToken() {
    _cachedAuthToken = null;
    _cachedTokenExpiresAt = null;
  }
}
