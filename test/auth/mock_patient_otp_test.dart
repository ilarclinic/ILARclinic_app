import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ilarclinic/core/providers/session_provider.dart';
import 'package:ilarclinic/core/services/message_central_otp_service.dart';
import 'package:ilarclinic/features/backend/auth_service.dart';

void main() {
  test(
      '9898989898 is treated as a patient number and authenticates with mock OTP 123456 without calling SMS gateway',
      () async {
    int networkCalls = 0;
    final mockClient = MockClient((request) async {
      networkCalls++;
      return http.Response('{"success":false}', 500);
    });

    final authService = AuthService();
    authService.configureOtpService(
      MessageCentralOtpService(client: mockClient),
    );

    expect(SessionNotifier.isStaffOrAdminPhone('9898989898'), isFalse);
    expect(AuthService.isMockPatientPhone('9898989898'), isTrue);
    expect(AuthService.isMockPatientPhone('+919898989898'), isTrue);

    final sendResult = await authService.requestOtpWithResult(
      rawPhone: '9898989898',
    );
    expect(sendResult.success, isTrue);
    expect(networkCalls, 0);

    final wrongOtpResult = await authService.verifyOtpWithResult(
      otp: '000000',
      rawPhone: '9898989898',
    );
    expect(wrongOtpResult.success, isFalse);
    expect(networkCalls, 0);

    final validOtpResult = await authService.verifyOtpWithResult(
      otp: '123456',
      rawPhone: '9898989898',
    );
    expect(validOtpResult.success, isTrue);
    expect(networkCalls, 0);
  });
}
