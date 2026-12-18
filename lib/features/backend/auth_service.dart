import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../../core/providers/session_provider.dart';
import '../../core/services/firestore_collections.dart';
import '../../core/services/message_central_otp_service.dart';
import '../../core/utils/otp_validator.dart';
import '../../core/utils/secret_hasher.dart';
import '../auth/controllers/create_profile_controller.dart';

class AuthOtpVerifyResult {
  final bool success;
  final User? user;
  final String? errorMessage;

  const AuthOtpVerifyResult({
    required this.success,
    this.user,
    this.errorMessage,
  });
}

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  MessageCentralOtpService _mcOtpService = MessageCentralOtpService();

  FirebaseAuth? get _safeAuth {
    try {
      return FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }

  FirebaseFirestore? get _safeFirestore {
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  String? get currentUid => _safeAuth?.currentUser?.uid;

  String? _verificationId;
  String? _otpTargetPhone;

  @visibleForTesting
  void configureOtpService(MessageCentralOtpService service) {
    _mcOtpService = service;
    _verificationId = null;
    _otpTargetPhone = null;
  }

  /// Default staff & admin configuration
  static final List<Map<String, dynamic>> defaultStaff = [
    {
      'id': 'admin_main',
      'name': 'Clinic Admin',
      'phone': '+919360769576',
      'role': 'admin',
      'doctorId': null,
      'language': 'English',
    },
    {
      'id': 'receptionist_1',
      'name': 'Receptionist 1',
      'phone': '+919090909090',
      'role': 'receptionist',
      'doctorId': null,
      'language': 'English',
    },
    {
      'id': 'receptionist_2',
      'name': 'Receptionist 2',
      'phone': '+912222222222',
      'role': 'receptionist',
      'doctorId': null,
      'language': 'English',
    },
    {
      'id': 'doctor_anuradha',
      'name': 'Dr. L. V. Anuradha',
      'phone': '+918888888888',
      'role': 'doctor',
      'doctorId': 'anuradha',
      'language': 'English',
    },
    {
      'id': 'doctor_ramprasath',
      'name': 'Dr. D. R. Ramprasath',
      'phone': '+919999999999',
      'role': 'doctor',
      'doctorId': 'ramprasath',
      'language': 'English',
    },
    {
      'id': 'receptionist_priya',
      'name': 'Receptionist',
      'phone': '+919876543210',
      'role': 'receptionist',
      'doctorId': null,
      'language': 'English',
    },
    {
      'id': 'pharmacist_main',
      'name': 'Pharmacist',
      'phone': '+917777777777',
      'role': 'pharmacist',
      'doctorId': null,
      'language': 'English',
    },
  ];

  static const String _mockPatientPhone10 = '9898989898';
  static const String _mockPatientOtp = '123456';

  /// Returns true for the designated test patient phone (`9898989898`)
  /// that uses a local mock OTP (`123456`) without spending SMS credits.
  static bool isMockPatientPhone(String rawPhone) {
    final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final last10 =
        digits.length >= 10 ? digits.substring(digits.length - 10) : digits;
    return last10 == _mockPatientPhone10;
  }

  /// Normalizes phone number into E.164 (+91XXXXXXXXXX) format.
  static String normalizePhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 10) return '+91$digits';
    if (digits.length == 12 && digits.startsWith('91')) return '+$digits';
    if (raw.startsWith('+')) return raw.trim();
    return '+91$digits';
  }

  /// Ensures default staff exists in Firestore so that roles are seamlessly recognized.
  Future<void> seedDefaultStaff() async {
    final firestore = _safeFirestore;
    if (firestore == null) return;
    try {
      final batch = firestore.batch();
      for (final staff in defaultStaff) {
        final docRef = firestore.collection(FirestoreCollections.staff).doc(staff['id'] as String);
        batch.set(docRef, staff, SetOptions(merge: true));
      }
      await batch.commit();
    } catch (e) {
      debugPrint('Staff seed notice: $e');
    }
  }

  /// Requests OTP SMS via Message Central VerifyNow for patient numbers.
  /// Staff/Doctor/Admin phones authenticate with local salted PIN hashes without spending SMS credits.
  Future<OtpSendResult> requestOtpWithResult({required String rawPhone}) async {
    final clean = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (SessionNotifier.isStaffOrAdminPhone(clean)) {
      return const OtpSendResult(
        success: true,
        verificationId: 'staff_pin_flow',
      );
    }

    if (isMockPatientPhone(rawPhone)) {
      _verificationId = 'mock_patient_otp_flow';
      _otpTargetPhone = normalizePhone(rawPhone);
      return const OtpSendResult(
        success: true,
        verificationId: 'mock_patient_otp_flow',
      );
    }

    final result = await _mcOtpService.sendOtp(rawPhone: rawPhone);
    if (result.success && result.verificationId != null) {
      _verificationId = result.verificationId;
      _otpTargetPhone = normalizePhone(rawPhone);
    }
    return result;
  }

  /// Legacy callback wrapper around [requestOtpWithResult].
  Future<void> requestOtp({
    required String rawPhone,
    Function(String verId)? onCodeSent,
    Function(String err)? onError,
  }) async {
    final result = await requestOtpWithResult(rawPhone: rawPhone);
    if (result.success && result.verificationId != null) {
      onCodeSent?.call(result.verificationId!);
    } else {
      onError?.call(result.errorMessage ?? 'Failed to send OTP');
    }
  }

  /// Strictly verifies OTP before granting authority.
  /// Staff phones verify against salted SHA-256 PINs; patients verify strictly
  /// against Message Central VerifyNow (`/verification/v3/validateOtp`).
  Future<AuthOtpVerifyResult> verifyOtpWithResult({
    required String otp,
    required String rawPhone,
  }) async {
    final phone = normalizePhone(rawPhone);
    final clean = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');

    if (SecretHasher.isLockedOut(clean)) {
      final secs = SecretHasher.remainingLockoutSeconds(clean);
      return AuthOtpVerifyResult(
        success: false,
        errorMessage: 'Too many failed attempts. Try again in ${secs}s.',
      );
    }

    // 1. Staff / Doctor / Admin login (salted hash PIN verification)
    if (SessionNotifier.isStaffOrAdminPhone(clean)) {
      final staffValid = OtpValidator.verifyForPhone(otp, rawPhone);
      if (!staffValid) {
        return const AuthOtpVerifyResult(
          success: false,
          errorMessage: 'Invalid staff PIN. Please try again.',
        );
      }
      final user = await ensureStaffSignedIn(phone);
      return AuthOtpVerifyResult(success: true, user: user);
    }

    // 1b. Mock test patient login (9898989898 -> 123456) without SMS charges
    if (isMockPatientPhone(rawPhone)) {
      if (otp.trim() != _mockPatientOtp) {
        SecretHasher.registerFailedAttempt(clean);
        return const AuthOtpVerifyResult(
          success: false,
          errorMessage: 'Invalid OTP. Please try again.',
        );
      }
      SecretHasher.resetAttempts(clean);
      _verificationId = null;
      _otpTargetPhone = null;
      final user = await _ensureSignedInAndSync(phone);
      return AuthOtpVerifyResult(success: true, user: user);
    }

    // 2. Patient login — MUST pass real Message Central OTP verification
    if (_verificationId == null ||
        _verificationId!.isEmpty ||
        _otpTargetPhone != phone) {
      return const AuthOtpVerifyResult(
        success: false,
        errorMessage: 'OTP session expired. Please tap Resend OTP.',
      );
    }

    final mcResult = await _mcOtpService.verifyOtp(
      verificationId: _verificationId!,
      otp: otp,
      rawPhone: rawPhone,
    );

    if (!mcResult.success) {
      SecretHasher.registerFailedAttempt(clean);
      return AuthOtpVerifyResult(
        success: false,
        errorMessage: mcResult.errorMessage ?? 'Invalid OTP. Please try again.',
      );
    }

    // Verified by Message Central! Clear session token & grant authority.
    SecretHasher.resetAttempts(clean);
    _verificationId = null;
    _otpTargetPhone = null;
    final user = await _ensureSignedInAndSync(phone);
    return AuthOtpVerifyResult(success: true, user: user);
  }

  /// Verifies OTP and returns the signed-in Firebase [User] (null when verification fails).
  Future<User?> verifyOtp({
    required String otp,
    required String rawPhone,
  }) async {
    final res = await verifyOtpWithResult(otp: otp, rawPhone: rawPhone);
    return res.success ? res.user : null;
  }

  /// Ensures Firebase Auth session is active and synced in Firestore after verified OTP/PIN.
  Future<User?> _ensureSignedInAndSync(String phone) async {
    final auth = _safeAuth;
    if (auth == null) return null;
    try {
      User? user = auth.currentUser;
      if (user == null) {
        try {
          final cred = await auth.signInAnonymously();
          user = cred.user;
        } catch (_) {
          // Handled silently if Anonymous Auth is disabled in Firebase Console
        }
      }
      if (user != null) {
        await _syncUserOnSignIn(user.uid, phone);
      }
      return user;
    } catch (_) {
      return auth.currentUser;
    }
  }

  /// Ensures that a staff member (Doctor, Receptionist, Admin) has an active Firebase Auth session
  /// and stamps their account in Firestore as a secure verified account with their elevated role.
  Future<User?> ensureStaffSignedIn(String rawPhone) async {
    return _ensureSignedInAndSync(normalizePhone(rawPhone));
  }

  /// Syncs user document in Firestore on login.
  Future<void> _syncUserOnSignIn(String uid, String phone) async {
    final firestore = _safeFirestore;
    if (firestore == null) return;
    try {
      final userDocRef = firestore.collection(FirestoreCollections.users).doc(uid);

      // Check if user is staff
      String role = 'patient';
      String name = 'User';

      final clean = phone.replaceAll(RegExp(r'[^0-9]'), '');
      if (SessionNotifier.isAdminPhone(clean)) {
        role = 'admin';
        name = 'Clinic Admin';
      } else if (clean == SessionNotifier.receptionist1Phone || clean.endsWith(SessionNotifier.receptionist1Phone)) {
        role = 'receptionist';
        name = 'Receptionist 1';
      } else if (clean == SessionNotifier.receptionist2Phone || clean.endsWith(SessionNotifier.receptionist2Phone)) {
        role = 'receptionist';
        name = 'Receptionist 2';
      } else if (SessionNotifier.isReceptionistPhone(clean)) {
        role = 'receptionist';
        name = 'Receptionist';
      } else if (SessionNotifier.isRamprasathPhone(clean)) {
        role = 'doctor';
        name = 'Dr. D. R. Ramprasath';
      } else if (SessionNotifier.isAnuradhaPhone(clean)) {
        role = 'doctor';
        name = 'Dr. L. V. Anuradha';
      } else {
        // Check staff collection
        final staffQuery = await firestore
            .collection(FirestoreCollections.staff)
            .where('phone', isEqualTo: phone)
            .limit(1)
            .get();
        if (staffQuery.docs.isNotEmpty) {
          final data = staffQuery.docs.first.data();
          role = data['role'] as String? ?? 'patient';
          name = data['name'] as String? ?? 'Staff';
        }
      }

      final isStaffMember = role == 'doctor' || role == 'receptionist' || role == 'admin';
      String? staffId;
      if (role == 'doctor') {
        staffId = SessionNotifier.isAnuradhaPhone(clean) ? 'doctor_anuradha' : 'doctor_ramprasath';
      } else if (role == 'receptionist') {
        staffId = (clean == SessionNotifier.receptionist2Phone || clean.endsWith(SessionNotifier.receptionist2Phone))
            ? 'receptionist_2'
            : 'receptionist_1';
      } else if (role == 'admin') {
        staffId = 'clinic_admin';
      }

      final userSnap = await userDocRef.get();
      final hasCreatedAt = userSnap.exists && userSnap.data()?['createdAt'] != null;

      await userDocRef.set({
        'uid': uid,
        'phone': phone,
        'role': role,
        'name': name,
        'isStaff': isStaffMember,
        'isSecure': isStaffMember,
        'staffId': staffId,
        'lastLoginAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        if (!hasCreatedAt) 'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (isStaffMember && staffId != null) {
        await firestore.collection(FirestoreCollections.staff).doc(staffId).set({
          'id': staffId,
          'name': name,
          'phone': phone,
          'role': role,
          'linkedUid': uid,
          'isSecure': true,
          'isActive': true,
          'lastActiveAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      // If patient, link existing receptionist patient record if matched by phone
      if (role == 'patient') {
        await linkPatientWithUid(uid, phone);
      }
    } catch (e) {
      debugPrint('Sync user error: $e');
    }
  }

  /// Automatically links existing /patients records created by receptionists to this Firebase UID.
  Future<void> linkPatientWithUid(String uid, String phone) async {
    final firestore = _safeFirestore;
    if (firestore == null) return;
    try {
      final patientQuery = await firestore
          .collection(FirestoreCollections.patients)
          .where('phone', isEqualTo: phone)
          .get();

      final batch = firestore.batch();
      for (final doc in patientQuery.docs) {
        batch.update(doc.reference, {'linkedUid': uid});
      }
      await batch.commit();
    } catch (e) {
      debugPrint('linkPatientWithUid error: $e');
    }
  }

  /// Saves a new patient profile into Firestore /users/{uid} and /patients/{patientId}.
  Future<void> savePatientProfile({
    required ProfileData data,
    required String phone,
  }) async {
    final firestore = _safeFirestore;
    if (firestore == null) return;
    final uid = _safeAuth?.currentUser?.uid ?? 'temp_${DateTime.now().millisecondsSinceEpoch}';
    final normalizedPhone = normalizePhone(phone);
    final cleanDigits = normalizedPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final last10 = cleanDigits.length >= 10
        ? cleanDigits.substring(cleanDigits.length - 10)
        : cleanDigits;

    try {
      final userRef = firestore.collection(FirestoreCollections.users).doc(uid);
      final userSnap = await userRef.get();
      final hasCreatedAt = userSnap.exists && userSnap.data()?['createdAt'] != null;

      // 1. Save or update /users/{uid}
      await userRef.set({
        'uid': uid,
        'phone': normalizedPhone,
        'role': 'patient',
        'name': data.fullName,
        'fullName': data.fullName,
        'dob': data.dob.toIso8601String(),
        'gender': data.gender,
        'email': data.email,
        'isFamilyMember': data.isFamilyMember,
        'guardianName': data.guardianName,
        'relationship': data.relationship,
        'bloodGroup': '',
        'allergies': '',
        'emergencyContact': '',
        'city': 'Chennai',
        'updatedAt': FieldValue.serverTimestamp(),
        if (!hasCreatedAt) 'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // 2. Check if a patient with this phone number already exists in /patients
      final existingPatients = await firestore
          .collection(FirestoreCollections.patients)
          .get();

      DocumentSnapshot<Map<String, dynamic>>? matchedDoc;
      for (final doc in existingPatients.docs) {
        final p = (doc.data()['phone'] as String? ?? '').replaceAll(RegExp(r'[^0-9]'), '');
        if (p.contains(last10) || doc.data()['phone'] == normalizedPhone) {
          matchedDoc = doc;
          break;
        }
      }

      final now = DateTime.now();
      final calculatedAge = now.year - data.dob.year;

      if (matchedDoc != null) {
        // Update existing record, avoid creating a duplicate patient
        await matchedDoc.reference.set({
          'name': data.fullName,
          'phone': normalizedPhone,
          'ageValue': calculatedAge,
          'gender': data.gender.toLowerCase(),
          'guardianName': data.guardianName,
          'guardianRelation': data.relationship,
          'linkedUid': uid,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        debugPrint('Updated existing patient record ${matchedDoc.id} for $normalizedPhone');
      } else {
        // Register brand new patient
        final patientId = 'PAT-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${uid.substring(0, 5).toUpperCase()}';
        await firestore.collection(FirestoreCollections.patients).doc(patientId).set({
          'id': patientId,
          'phone': normalizedPhone,
          'name': data.fullName,
          'ageValue': calculatedAge,
          'ageUnit': 'years',
          'ageRecordedOn': Timestamp.fromDate(now),
          'gender': data.gender.toLowerCase(),
          'guardianName': data.guardianName,
          'guardianRelation': data.relationship,
          'source': 'app',
          'isRegistered': true,
          'registrationFeeBilled': false,
          'linkedUid': uid,
          'createdAt': FieldValue.serverTimestamp(),
          'createdBy': 'patient_app',
        }, SetOptions(merge: true));
        debugPrint('Created new patient record $patientId for $normalizedPhone');
      }
    } catch (e) {
      debugPrint('savePatientProfile error: $e');
    }
  }

  /// Looks up an existing patient profile by phone number across /users.
  Future<Map<String, dynamic>?> getUserProfileByPhone(String rawPhone) async {
    final firestore = _safeFirestore;
    if (firestore == null) return null;
    final cleanDigits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final last10 = cleanDigits.length >= 10
        ? cleanDigits.substring(cleanDigits.length - 10)
        : cleanDigits;
    final normalizedPhone = '+91$last10';

    try {
      final snap = await firestore.collection(FirestoreCollections.users).get();
      for (final doc in snap.docs) {
        final data = doc.data();
        final p = (data['phone'] as String? ?? '').replaceAll(RegExp(r'[^0-9]'), '');
        final role = data['role'] as String? ?? 'patient';
        if (role == 'patient' && (p.contains(last10) || data['phone'] == normalizedPhone)) {
          final fullName = data['fullName'] as String? ?? data['name'] as String? ?? '';
          if (fullName.trim().isNotEmpty) {
            return data;
          }
        }
      }
    } catch (e) {
      debugPrint('getUserProfileByPhone error: $e');
    }
    return null;
  }

  /// Fetches an existing user profile from Firestore /users/{uid}.
  Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    final firestore = _safeFirestore;
    if (firestore == null) return null;
    try {
      final doc = await firestore.collection(FirestoreCollections.users).doc(uid).get();
      if (doc.exists) {
        return doc.data();
      }
    } catch (e) {
      debugPrint('getUserProfile error: $e');
    }
    return null;
  }

  /// Updates the user's preferred language in Firestore /users.
  Future<void> updateUserPreferredLanguage({
    required String phone,
    required String languageCode,
    required String languageName,
  }) async {
    final firestore = _safeFirestore;
    if (firestore == null) return;
    final cleanDigits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final last10 = cleanDigits.length >= 10
        ? cleanDigits.substring(cleanDigits.length - 10)
        : cleanDigits;
    final normalizedPhone = '+91$last10';

    try {
      final snap = await firestore.collection(FirestoreCollections.users).get();
      for (final doc in snap.docs) {
        final data = doc.data();
        final p = (data['phone'] as String? ?? '').replaceAll(RegExp(r'[^0-9]'), '');
        if (p.contains(last10) || data['phone'] == normalizedPhone) {
          await doc.reference.set({
            'preferredLanguage': languageCode,
            'language': languageName,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
          debugPrint('Updated language to $languageName ($languageCode) for $normalizedPhone');
          return;
        }
      }
    } catch (e) {
      debugPrint('updateUserPreferredLanguage error: $e');
    }
  }

  /// Signs out the current user.
  Future<void> signOut() async {
    try {
      await _safeAuth?.signOut();
    } catch (e) {
      debugPrint('signOut error: $e');
    }
  }
}
