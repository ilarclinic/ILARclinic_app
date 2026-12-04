import '../../backend/auth_service.dart';

/// Sign In controller — powered by Firebase Phone Authentication.
class SignInController {
  final AuthService _authService = AuthService();

  /// Requests an OTP SMS via Firebase Auth.
  Future<void> requestOtp({required String phone}) async {
    await _authService.requestOtp(rawPhone: phone);
  }

  void dispose() {}
}
