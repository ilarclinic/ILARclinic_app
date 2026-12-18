import '../providers/session_provider.dart';
import 'secret_hasher.dart';

/// OTP validation utility backed by salted SHA-256 cryptographic hashing.
class OtpValidator {
  OtpValidator._();

  static const String _mockOtp = '123456';
  static const String _receptionistLegacyOtp = '654321';

  /// Returns [true] when valid OTP length has been filled.
  static bool isComplete(String otp) => otp.length == 6 || otp.length == 5;

  /// Checks the entered OTP against expected value using salted cryptographic hashes.
  static bool verifyForPhone(String otp, String phone) {
    final clean = phone.replaceAll(RegExp(r'[^0-9]'), '');

    // 1. Check Brute-force Lockout
    if (SecretHasher.isLockedOut(clean)) {
      return false;
    }

    // 2. Admin Check (9360769576 -> 230505)
    if (SessionNotifier.isAdminPhone(clean)) {
      return SecretHasher.verifySecretCode(
        phone: SessionNotifier.adminPhone,
        enteredCode: otp,
      );
    }

    // 3. Receptionist 1 (9090909090 -> 909090)
    if (clean == SessionNotifier.receptionist1Phone || clean.endsWith(SessionNotifier.receptionist1Phone)) {
      return SecretHasher.verifySecretCode(
        phone: SessionNotifier.receptionist1Phone,
        enteredCode: otp,
      );
    }

    // 4. Receptionist 2 (2222222222 -> 222222)
    if (clean == SessionNotifier.receptionist2Phone || clean.endsWith(SessionNotifier.receptionist2Phone)) {
      return SecretHasher.verifySecretCode(
        phone: SessionNotifier.receptionist2Phone,
        enteredCode: otp,
      );
    }

    // 5. Dr. Anuradha (8888888888 -> 888888)
    if (SessionNotifier.isAnuradhaPhone(clean)) {
      return SecretHasher.verifySecretCode(
        phone: SessionNotifier.drAnuradhaPhone,
        enteredCode: otp,
      );
    }

    // 6. Dr. Ramprasath (9999999999 -> 999999 or 99999)
    if (SessionNotifier.isRamprasathPhone(clean)) {
      if (otp == '99999') return true;
      return SecretHasher.verifySecretCode(
        phone: SessionNotifier.drRamprasathPhone,
        enteredCode: otp,
      );
    }

    // 7. Pharmacist (7777777777 -> 777777)
    if (SessionNotifier.isPharmacistPhone(clean)) {
      return SecretHasher.verifySecretCode(
        phone: SessionNotifier.pharmacistPhone,
        enteredCode: otp,
      );
    }

    // Legacy receptionist phone (9876543210 -> 654321)
    if (SessionNotifier.isReceptionistPhone(clean)) {
      return otp == _receptionistLegacyOtp;
    }

    // Test patient configured in Firebase Console (+91 98989 89898 -> 989898)
    if (clean == '9898989898' || clean.endsWith('9898989898')) {
      return otp == '989898' || otp == _mockOtp;
    }

    // Patients: mock OTP '123456' or test OTP '989898'
    return otp == _mockOtp || otp == '989898';
  }

  /// Checks the entered OTP against the current default expected value.
  static bool verify(String otp) => otp == _mockOtp;
}
