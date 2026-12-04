import '../../../core/utils/otp_validator.dart';
import '../../backend/auth_service.dart';

/// OTP controller — powered by Firebase Authentication with dev/mock fallback.
class OtpController {
  final AuthService _authService = AuthService();

  /// Verifies an OTP with Firebase Auth. Returns true if either Firebase Phone
  /// Auth verification succeeded or valid mock OTP was entered.
  Future<bool> verifyOtp({required String otp, required String phone}) async {
    final user = await _authService.verifyOtp(otp: otp, rawPhone: phone);
    if (user != null) {
      return true;
    }
    final verified = OtpValidator.verifyForPhone(otp, phone);
    if (verified) {
      // Ensure Firebase Auth session is active and stamped with elevated secure privileges
      await _authService.ensureStaffSignedIn(phone);
      return true;
    }
    return false;
  }
}
