import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ilarclinic/core/services/message_central_otp_service.dart';
import 'package:ilarclinic/core/utils/secret_hasher.dart';
import 'package:ilarclinic/features/backend/auth_service.dart';

String _fakeJwtWithExp(int expSeconds) {
  final header = base64Url.encode(utf8.encode('{"alg":"HS512"}'));
  final payload = base64Url.encode(utf8.encode('{"exp":$expSeconds}'));
  return '$header.$payload.sig';
}

void main() {
  group('MessageCentralOtpService Direct Mode Tests', () {
    test(
      'generates token once, sends 6-digit OTP SMS, and validates OTP with GET',
      () async {
        int tokenCalls = 0;
        final futureExp =
            DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
            1000;
        final jwt = _fakeJwtWithExp(futureExp);

        final client = MockClient((request) async {
          if (request.url.path == '/auth/v1/authentication/token') {
            tokenCalls++;
            expect(request.method, 'GET');
            expect(request.url.queryParameters['customerId'], 'CUST-1');
            expect(request.url.queryParameters['key'], 'BASE64KEY');
            return http.Response(
              jsonEncode({'status': 200, 'token': jwt}),
              200,
            );
          }

          if (request.url.path == '/verification/v3/send') {
            expect(request.method, 'POST');
            expect(request.headers['authToken'], jwt);
            expect(request.url.queryParameters['countryCode'], '91');
            expect(request.url.queryParameters['flowType'], 'SMS');
            expect(request.url.queryParameters['otpLength'], '6');
            expect(request.url.queryParameters['mobileNumber'], '9876543210');
            return http.Response(
              jsonEncode({
                'responseCode': 200,
                'message': 'SUCCESS',
                'data': {
                  'verificationId': 'VER-9988',
                  'mobileNumber': '9876543210',
                  'responseCode': '200',
                  'timeout': '60',
                },
              }),
              200,
            );
          }

          if (request.url.path == '/verification/v3/validateOtp') {
            expect(request.method, 'GET');
            expect(request.headers['authToken'], jwt);
            expect(request.url.queryParameters['verificationId'], 'VER-9988');
            final code = request.url.queryParameters['code'];
            if (code == '482910') {
              return http.Response(
                jsonEncode({
                  'responseCode': 200,
                  'message': 'SUCCESS',
                  'data': {
                    'verificationId': 'VER-9988',
                    'responseCode': '200',
                    'verificationStatus': 'VERIFICATION_COMPLETED',
                  },
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode({
                'responseCode': 702,
                'message': 'WRONG_OTP_PROVIDED',
                'data': {
                  'verificationId': 'VER-9988',
                  'responseCode': '702',
                  'verificationStatus': 'VERIFICATION_FAILED',
                },
              }),
              200,
            );
          }

          return http.Response('Not found', 404);
        });

        final service = MessageCentralOtpService(
          client: client,
          customerId: 'CUST-1',
          base64Key: 'BASE64KEY',
          email: 'clinic@example.com',
        );

        final sendRes = await service.sendOtp(rawPhone: '+91 98765 43210');
        expect(sendRes.success, isTrue);
        expect(sendRes.verificationId, 'VER-9988');
        expect(tokenCalls, 1);

        // Wrong OTP rejected
        final wrongRes = await service.verifyOtp(
          verificationId: sendRes.verificationId!,
          otp: '000000',
        );
        expect(wrongRes.success, isFalse);
        expect(wrongRes.errorMessage, contains('Incorrect OTP'));
        expect(tokenCalls, 1); // Cached token reused!

        // Correct OTP succeeds
        final okRes = await service.verifyOtp(
          verificationId: sendRes.verificationId!,
          otp: '482910',
        );
        expect(okRes.success, isTrue);
        expect(okRes.verificationStatus, 'VERIFICATION_COMPLETED');
      },
    );

    test('refreshes authToken automatically when Message Central returns 401', () async {
      int tokenCalls = 0;
      int sendCalls = 0;

      final client = MockClient((request) async {
        if (request.url.path == '/auth/v1/authentication/token') {
          tokenCalls++;
          return http.Response(
            jsonEncode({'status': 200, 'token': 'token_$tokenCalls'}),
            200,
          );
        }
        if (request.url.path == '/verification/v3/send') {
          sendCalls++;
          if (request.headers['authToken'] == 'token_1') {
            return http.Response('Unauthorized', 401);
          }
          return http.Response(
            jsonEncode({
              'responseCode': 200,
              'data': {'verificationId': 'VER-RETRY', 'timeout': '60'},
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final service = MessageCentralOtpService(
        client: client,
        customerId: 'CUST-1',
        base64Key: 'BASE64KEY',
      );

      final res = await service.sendOtp(rawPhone: '9876543210');
      expect(res.success, isTrue);
      expect(res.verificationId, 'VER-RETRY');
      expect(tokenCalls, 2);
      expect(sendCalls, 2);
    });
  });

  group('MessageCentralOtpService Proxy Mode Tests (Public Release)', () {
    test('defaults to live public release Cloudflare Worker URL', () {
      final defaultService = MessageCentralOtpService();
      expect(defaultService.usesProxy, isTrue);
      expect(defaultService.isConfigured, isTrue);
      expect(
        defaultService.proxyUrl,
        'https://messagecentral.ilarclinic.workers.dev',
      );
    });

    test('calls Cloudflare Worker /otp/send and /otp/verify without client secrets', () async {
      final client = MockClient((request) async {
        expect(request.url.toString(), startsWith('https://otp.ilar.workers.dev/otp/'));
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        expect(payload.containsKey('customerId'), isFalse);
        expect(payload.containsKey('key'), isFalse);

        if (request.url.path == '/otp/send') {
          expect(payload['mobileNumber'], '9123456789');
          expect(payload['otpLength'], 6);
          return http.Response(
            jsonEncode({
              'success': true,
              'verificationId': 'PROXY-VER-1',
              'timeout': 60,
            }),
            200,
          );
        }

        if (request.url.path == '/otp/verify') {
          expect(payload['verificationId'], 'PROXY-VER-1');
          final ok = payload['code'] == '654123';
          return http.Response(
            jsonEncode({
              'success': ok,
              'responseCode': ok ? 200 : 702,
              'verificationStatus': ok ? 'VERIFICATION_COMPLETED' : 'VERIFICATION_FAILED',
              'errorMessage': ok ? null : 'Invalid OTP',
            }),
            ok ? 200 : 400,
          );
        }

        return http.Response('Not found', 404);
      });

      final service = MessageCentralOtpService(
        client: client,
        proxyUrl: 'https://otp.ilar.workers.dev/',
      );
      expect(service.usesProxy, isTrue);
      expect(service.isConfigured, isTrue);

      final sendRes = await service.sendOtp(rawPhone: '+91 91234 56789');
      expect(sendRes.success, isTrue);
      expect(sendRes.verificationId, 'PROXY-VER-1');

      final failVerify = await service.verifyOtp(
        verificationId: sendRes.verificationId!,
        otp: '111111',
      );
      expect(failVerify.success, isFalse);

      final passVerify = await service.verifyOtp(
        verificationId: sendRes.verificationId!,
        otp: '654123',
      );
      expect(passVerify.success, isTrue);
    });
  });

  group('AuthService Strict OTP Authority Tests', () {
    test('never grants patient authority on wrong OTP; grants authority only on verified OTP', () async {
      const patientPhone = '+919555111222';
      SecretHasher.resetAttempts(patientPhone);

      int sendCounter = 0;
      final client = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (request.url.path == '/otp/send') {
          sendCounter++;
          return http.Response(
            jsonEncode({
              'success': true,
              'verificationId': 'VER-$sendCounter',
              'timeout': 60,
            }),
            200,
          );
        }
        if (request.url.path == '/otp/verify') {
          expect(body['mobileNumber'], '9555111222');
          final ok =
              body['verificationId'] == 'VER-1' && body['code'] == '777888';
          return http.Response(
            jsonEncode({
              'success': ok,
              'responseCode': ok ? 200 : 702,
              'verificationStatus': ok
                  ? 'VERIFICATION_COMPLETED'
                  : 'VERIFICATION_FAILED',
            }),
            ok ? 200 : 400,
          );
        }
        return http.Response('Not found', 404);
      });

      final authService = AuthService();
      authService.configureOtpService(
        MessageCentralOtpService(
          client: client,
          proxyUrl: 'https://otp.ilar.workers.dev',
        ),
      );

      // 1. Before sending OTP -> denied
      final uninitialized = await authService.verifyOtpWithResult(
        otp: '777888',
        rawPhone: patientPhone,
      );
      expect(uninitialized.success, isFalse);

      // 2. Request OTP
      final sendRes = await authService.requestOtpWithResult(rawPhone: patientPhone);
      expect(sendRes.success, isTrue);

      // 3. Wrong OTP -> strictly denied
      final wrong = await authService.verifyOtpWithResult(
        otp: '123456',
        rawPhone: patientPhone,
      );
      expect(wrong.success, isFalse);

      // 4. Verified OTP -> granted!
      final valid = await authService.verifyOtpWithResult(
        otp: '777888',
        rawPhone: patientPhone,
      );
      expect(valid.success, isTrue);
    });

    test('staff PIN phones bypass SMS gateway and verify via SecretHasher', () async {
      int httpCalls = 0;
      final client = MockClient((_) async {
        httpCalls++;
        return http.Response('Should not be called', 500);
      });

      final authService = AuthService();
      authService.configureOtpService(
        MessageCentralOtpService(
          client: client,
          proxyUrl: 'https://otp.ilar.workers.dev',
        ),
      );
      SecretHasher.resetAttempts('8888888888');

      final sendRes = await authService.requestOtpWithResult(rawPhone: '8888888888');
      expect(sendRes.success, isTrue);
      expect(httpCalls, 0);

      final badPin = await authService.verifyOtpWithResult(
        otp: '000000',
        rawPhone: '8888888888',
      );
      expect(badPin.success, isFalse);

      final goodPin = await authService.verifyOtpWithResult(
        otp: '888888',
        rawPhone: '8888888888',
      );
      expect(goodPin.success, isTrue);
      expect(httpCalls, 0);
    });
  });
}
