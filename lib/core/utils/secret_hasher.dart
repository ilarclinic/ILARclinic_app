import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

class SecretHasher {
  SecretHasher._();

  // ── Brute Force Rate Limiting State ──────────────────────────────────────────
  static final Map<String, int> _failedAttempts = {};
  static final Map<String, DateTime> _lockoutUntil = {};
  static const int maxAttempts = 5;
  static const Duration lockoutDuration = Duration(minutes: 5);

  /// Strips any country code or formatting so lookup keys are always the base 10 digits.
  static String normalizePhone(String phone) {
    var digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 10 && digits.startsWith('91')) {
      digits = digits.substring(digits.length - 10);
    }
    return digits;
  }

  /// Generates a cryptographic SHA-256 salted hash of the secret code.
  static String hashSecret({
    required String phone,
    required String code,
    required String salt,
  }) {
    final cleanPhone = normalizePhone(phone);
    final payload = '$cleanPhone:$salt:$code';
    return sha256.convert(utf8.encode(payload)).toString();
  }

  /// Generates a random 32-character hexadecimal salt string.
  static String generateSalt() {
    final rand = Random.secure();
    final bytes = List<int>.generate(16, (_) => rand.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Pre-configured fixed salts for the 4 staff and 1 admin user.
  static const Map<String, String> defaultSalts = {
    '9090909090': 'salt_ilar_rec_1_f83a09d1',
    '2222222222': 'salt_ilar_rec_2_b94e77c2',
    '8888888888': 'salt_ilar_anu_3_c71f28e3',
    '9999999999': 'salt_ilar_ram_4_d60a19f4',
    '9360769576': 'salt_ilar_adm_5_e51b32a5',
    '7777777777': 'salt_ilar_pharm_6_a42c81f6',
  };

  /// Returns precomputed valid hashes for default clinical credentials.
  static Map<String, String> get defaultHashes => {
    '9090909090': hashSecret(
      phone: '9090909090',
      code: '909090',
      salt: defaultSalts['9090909090']!,
    ),
    '2222222222': hashSecret(
      phone: '2222222222',
      code: '222222',
      salt: defaultSalts['2222222222']!,
    ),
    '8888888888': hashSecret(
      phone: '8888888888',
      code: '888888',
      salt: defaultSalts['8888888888']!,
    ),
    '9999999999': hashSecret(
      phone: '9999999999',
      code: '999999',
      salt: defaultSalts['9999999999']!,
    ),
    '9360769576': hashSecret(
      phone: '9360769576',
      code: '230505',
      salt: defaultSalts['9360769576']!,
    ),
    '7777777777': hashSecret(
      phone: '7777777777',
      code: '777777',
      salt: defaultSalts['7777777777']!,
    ),
  };

  /// Checks if a phone number is locked out due to multiple failed attempts.
  static bool isLockedOut(String phone) {
    final clean = normalizePhone(phone);
    final lockedTime = _lockoutUntil[clean];
    if (lockedTime != null) {
      if (DateTime.now().isBefore(lockedTime)) {
        return true;
      } else {
        _lockoutUntil.remove(clean);
        _failedAttempts.remove(clean);
      }
    }
    return false;
  }

  /// Returns remaining lockout time in seconds.
  static int remainingLockoutSeconds(String phone) {
    final clean = normalizePhone(phone);
    final lockedTime = _lockoutUntil[clean];
    if (lockedTime != null) {
      final diff = lockedTime.difference(DateTime.now()).inSeconds;
      return diff > 0 ? diff : 0;
    }
    return 0;
  }

  /// Registers a failed login attempt and locks out if threshold reached.
  static void registerFailedAttempt(String phone) {
    final clean = normalizePhone(phone);
    final count = (_failedAttempts[clean] ?? 0) + 1;
    _failedAttempts[clean] = count;
    if (count >= maxAttempts) {
      _lockoutUntil[clean] = DateTime.now().add(lockoutDuration);
    }
  }

  /// Clears failed attempts upon successful login.
  static void resetAttempts(String phone) {
    final clean = normalizePhone(phone);
    _failedAttempts.remove(clean);
    _lockoutUntil.remove(clean);
  }

  /// Verifies entered secret code against salted hash.
  static bool verifySecretCode({
    required String phone,
    required String enteredCode,
    String? expectedHash,
    String? salt,
  }) {
    if (isLockedOut(phone)) {
      return false;
    }

    final clean = normalizePhone(phone);
    final effectiveSalt = salt ?? defaultSalts[clean];
    final effectiveHash = expectedHash ?? defaultHashes[clean];

    if (effectiveSalt == null || effectiveHash == null) {
      return false;
    }

    final computed = hashSecret(
      phone: clean,
      code: enteredCode,
      salt: effectiveSalt,
    );

    final isValid = computed == effectiveHash;
    if (isValid) {
      resetAttempts(clean);
    } else {
      registerFailedAttempt(clean);
    }
    return isValid;
  }
}
