import '../../../core/services/message_central_otp_service.dart';
import '../../backend/auth_service.dart';

/// OTP controller — strictly verifies patient OTPs via Message Central VerifyNow
/// and staff/admin PINs via salted SHA-256 verification before granting access.
class OtpController {
  final AuthService _authService = AuthService();

  /// Verifies OTP/PIN and returns structured result with any error message.
  Future<AuthOtpVerifyResult> verifyOtpWithResult({
    required String otp,
    required String phone,
  }) {
    return _authService.verifyOtpWithResult(otp: otp, rawPhone: phone);
  }

  /// Legacy boolean wrapper around [verifyOtpWithResult].
  Future<bool> verifyOtp({required String otp, required String phone}) async {
    final res = await verifyOtpWithResult(otp: otp, phone: phone);
    return res.success;
  }

  /// Requests a fresh OTP SMS on Resend tap.
  Future<OtpSendResult> resendOtp({required String phone}) {
    return _authService.requestOtpWithResult(rawPhone: phone);
  }
}
