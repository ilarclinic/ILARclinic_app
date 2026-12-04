import 'error_messages.dart';

/// Validates Indian mobile numbers (10-digit, must start with 6-9).
///
/// Input formatters in [PhoneTextField] already strip non-digits and cap at
/// 10 chars, so by the time [validate] is called the only remaining checks
/// are length and valid prefix.
class PhoneValidator {
  PhoneValidator._();

  /// Valid first digits for Indian mobile numbers (TRAI allocation).
  static const Set<String> _validPrefixes = {'6', '7', '8', '9'};

  /// Returns a localised error string, or [null] if the value is valid.
  static String? validate(String? value) {
    if (value == null || value.trim().isEmpty) {
      return ErrorMessages.phoneEmpty;
    }
    final digits = value.trim();
    if (digits.length < 10) {
      return ErrorMessages.phoneInvalidLength;
    }
    if (!_validPrefixes.contains(digits[0])) {
      return ErrorMessages.phoneInvalidPrefix;
    }
    return null; // valid
  }

  /// Returns [true] when the value is exactly 10 digits with a valid prefix.
  /// Used to gate the "Get OTP" button without triggering visible error text.
  static bool isComplete(String value) {
    return value.length == 10 &&
        value.isNotEmpty &&
        _validPrefixes.contains(value[0]);
  }
}
