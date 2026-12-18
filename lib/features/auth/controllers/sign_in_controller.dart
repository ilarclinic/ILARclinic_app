import '../../../core/services/message_central_otp_service.dart';
import '../../backend/auth_service.dart';

/// Sign In controller — dispatches patient OTP SMS via Message Central VerifyNow.
class SignInController {
  final AuthService _authService = AuthService();

  /// Requests an OTP SMS via Message Central (or skips SMS for staff PIN phones).
  Future<OtpSendResult> requestOtp({required String phone}) {
    return _authService.requestOtpWithResult(rawPhone: phone);
  }

  void dispose() {}
}
