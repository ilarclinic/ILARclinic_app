/// All user-facing error / validation strings in one place.
/// Never inline error text in widgets — always reference this class.
class ErrorMessages {
  ErrorMessages._();

  // ── Phone validation ───────────────────────────────────────────────────────
  static const String phoneEmpty         = 'Please enter your phone number';
  static const String phoneInvalidLength = 'Enter a valid 10-digit number';
  static const String phoneInvalidPrefix = 'Enter a valid Indian mobile number';

  // ── OTP validation ─────────────────────────────────────────────────────────
  static const String otpInvalid    = 'Invalid OTP. Please try again.';
  static const String otpIncomplete = 'Please enter all 6 digits';

  // ── Consent ────────────────────────────────────────────────────────────────
  static const String consentRequired =
      'Please accept the required consents to continue';

  // ── Profile creation ───────────────────────────────────────────────────────
  static const String fullNameEmpty     = 'Please enter your full name';
  static const String fullNameTooShort  = 'Name must be at least 3 letters';
  static const String dobEmpty          = 'Please select your date of birth';
  static const String genderEmpty       = 'Please select your gender';
  static const String emailInvalid      = 'Please enter a valid email address';
  static const String guardianNameEmpty = "Please enter guardian's full name";
  static const String guardianTooShort  = "Guardian's name must be at least 3 letters";
  static const String relationshipEmpty = 'Please select a relationship';

  // ── Generic ────────────────────────────────────────────────────────────────
  static const String genericError =
      'Something went wrong. Please try again.';
}
