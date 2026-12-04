import 'package:flutter/services.dart';
import 'error_messages.dart';

/// Formatter for name fields: permits only letters and spaces.
/// Strictly prohibits numbers, symbols, and emojis.
class NameInputFormatter extends TextInputFormatter {
  static final TextInputFormatter _formatter =
      FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z ]'));

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return _formatter.formatEditUpdate(oldValue, newValue);
  }
}

/// Formatter for email fields: allows standard characters only.
/// Strictly denies emojis, spaces, and unsupported symbols.
class EmailInputFormatter extends TextInputFormatter {
  static final TextInputFormatter _formatter =
      FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9@._+\-]'));

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return _formatter.formatEditUpdate(oldValue, newValue);
  }
}

/// Validation rules and utility calculations for the Profile Creation screen.
class ProfileValidators {
  ProfileValidators._();

  // Strict email regex matching RFC standard email addresses
  static final RegExp _emailRegex = RegExp(
    r"^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+$",
  );

  /// Counts the actual letters in a string (ignoring spaces).
  static int _letterCount(String value) {
    return value.replaceAll(RegExp(r'[^a-zA-Z]'), '').length;
  }

  /// Validates full name input: requires at least 3 letters.
  static String? validateFullName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return ErrorMessages.fullNameEmpty;
    }
    if (_letterCount(value) < 3) {
      return ErrorMessages.fullNameTooShort;
    }
    return null;
  }

  /// Validates guardian name: requires at least 3 letters when enabled.
  static String? validateGuardianName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return ErrorMessages.guardianNameEmpty;
    }
    if (_letterCount(value) < 3) {
      return ErrorMessages.guardianTooShort;
    }
    return null;
  }

  /// Validates email format strictly.
  /// If empty, it is considered valid (email is optional).
  /// If provided, checks for correct syntax, domain, and TLD.
  static String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null; // Email is optional
    }
    final trimmed = value.trim();

    if (trimmed.contains('..') ||
        trimmed.startsWith('.') ||
        trimmed.endsWith('.') ||
        !trimmed.contains('@') ||
        !_emailRegex.hasMatch(trimmed)) {
      return ErrorMessages.emailInvalid;
    }

    final parts = trimmed.split('@');
    if (parts.length != 2) return ErrorMessages.emailInvalid;

    final domain = parts[1];
    final lastDotIndex = domain.lastIndexOf('.');
    if (lastDotIndex == -1 || lastDotIndex == domain.length - 1) {
      return ErrorMessages.emailInvalid;
    }

    final tld = domain.substring(lastDotIndex + 1);
    if (tld.length < 2) {
      return ErrorMessages.emailInvalid;
    }

    return null;
  }

  /// Calculates precise age in years from date of birth.
  static int calculateAge(DateTime dob) {
    final now = DateTime.now();
    int age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return age < 0 ? 0 : age;
  }

  /// Formats the calculated age for display (e.g. "Age: 34 years").
  static String formatAgeString(DateTime dob) {
    final age = calculateAge(dob);
    if (age == 1) {
      return 'Age: 1 year';
    }
    return 'Age: $age years';
  }
}
