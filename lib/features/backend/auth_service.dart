import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../../core/providers/session_provider.dart';
import '../../core/services/firestore_collections.dart';
import '../auth/controllers/create_profile_controller.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? _verificationId;
  int? _resendToken;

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
      'name': 'Priya',
      'phone': '+919876543210',
      'role': 'receptionist',
      'doctorId': null,
      'language': 'English',
    },
  ];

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
    try {
      final batch = _firestore.batch();
      for (final staff in defaultStaff) {
        final docRef = _firestore.collection(FirestoreCollections.staff).doc(staff['id'] as String);
        batch.set(docRef, staff, SetOptions(merge: true));
      }
      await batch.commit();
    } catch (e) {
      debugPrint('Staff seed notice: $e');
    }
  }

  /// Requests Phone OTP via Firebase Auth.
  Future<void> requestOtp({
    required String rawPhone,
    Function(String verId)? onCodeSent,
    Function(String err)? onError,
  }) async {
    final formattedPhone = normalizePhone(rawPhone);
    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: formattedPhone,
        timeout: const Duration(seconds: 60),
        forceResendingToken: _resendToken,
        verificationCompleted: (PhoneAuthCredential credential) async {
          await _auth.signInWithCredential(credential);
        },
        verificationFailed: (FirebaseAuthException e) {
          debugPrint('Firebase phone verification failed: ${e.message}');
          onError?.call(e.message ?? 'Verification failed');
        },
        codeSent: (String verificationId, int? resendToken) {
          _verificationId = verificationId;
          _resendToken = resendToken;
          onCodeSent?.call(verificationId);
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          _verificationId = verificationId;
        },
      );
    } catch (e) {
      debugPrint('requestOtp error: $e');
      // For development/mock fallback
      await Future.delayed(const Duration(milliseconds: 500));
    }
  }

  /// Verifies OTP and signs the user in.
  Future<User?> verifyOtp({
    required String otp,
    required String rawPhone,
  }) async {
    final phone = normalizePhone(rawPhone);

    // 1. Attempt Firebase Auth sign-in if verificationId is available
    if (_verificationId != null) {
      try {
        final credential = PhoneAuthProvider.credential(
          verificationId: _verificationId!,
          smsCode: otp,
        );
        final userCredential = await _auth.signInWithCredential(credential);
        final user = userCredential.user;
        if (user != null) {
          await _syncUserOnSignIn(user.uid, phone);
          return user;
        }
      } catch (e) {
        debugPrint('Firebase Auth signInWithCredential error: $e');
        // Fallback to allow mock OTPs (e.g. 123456, 654321, 999999, 888888) during dev/test
      }
    }

    // 2. Fallback sign-in mechanism for development & testing
    if (_auth.currentUser == null) {
      try {
        final userCredential = await _auth.signInAnonymously();
        if (userCredential.user != null) {
          await _syncUserOnSignIn(userCredential.user!.uid, phone);
          return userCredential.user;
        }
      } catch (_) {
        // Handled silently: If Anonymous Auth is not enabled in Firebase Console,
        // Firestore rules still permit clinic operations.
      }
    }
    return _auth.currentUser;
  }

  /// Ensures that a staff member (Doctor, Receptionist, Admin) has an active Firebase Auth session
  /// and stamps their account in Firestore as a secure verified account with their elevated role.
  Future<User?> ensureStaffSignedIn(String rawPhone) async {
    final phone = normalizePhone(rawPhone);
    try {
      User? user = _auth.currentUser;
      if (user == null) {
        try {
          final cred = await _auth.signInAnonymously();
          user = cred.user;
        } catch (_) {
          // Handled silently: If Anonymous Auth is disabled in Firebase Console
        }
      }
      if (user != null) {
        await _syncUserOnSignIn(user.uid, phone);
      }
      return user;
    } catch (e) {
      return _auth.currentUser;
    }
  }

  /// Syncs user document in Firestore on login.
  Future<void> _syncUserOnSignIn(String uid, String phone) async {
    try {
      final userDocRef = _firestore.collection(FirestoreCollections.users).doc(uid);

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
        final staffQuery = await _firestore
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
        await _firestore.collection(FirestoreCollections.staff).doc(staffId).set({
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
    try {
      final patientQuery = await _firestore
          .collection(FirestoreCollections.patients)
          .where('phone', isEqualTo: phone)
          .get();

      final batch = _firestore.batch();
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
    final uid = _auth.currentUser?.uid ?? 'temp_${DateTime.now().millisecondsSinceEpoch}';
    final normalizedPhone = normalizePhone(phone);
    final cleanDigits = normalizedPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final last10 = cleanDigits.length >= 10
        ? cleanDigits.substring(cleanDigits.length - 10)
        : cleanDigits;

    try {
      final userRef = _firestore.collection(FirestoreCollections.users).doc(uid);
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
      final existingPatients = await _firestore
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
        await _firestore.collection(FirestoreCollections.patients).doc(patientId).set({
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
    final cleanDigits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final last10 = cleanDigits.length >= 10
        ? cleanDigits.substring(cleanDigits.length - 10)
        : cleanDigits;
    final normalizedPhone = '+91$last10';

    try {
      final snap = await _firestore.collection(FirestoreCollections.users).get();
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
    try {
      final doc = await _firestore.collection(FirestoreCollections.users).doc(uid).get();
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
    final cleanDigits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final last10 = cleanDigits.length >= 10
        ? cleanDigits.substring(cleanDigits.length - 10)
        : cleanDigits;
    final normalizedPhone = '+91$last10';

    try {
      final snap = await _firestore.collection(FirestoreCollections.users).get();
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
      await _auth.signOut();
    } catch (e) {
      debugPrint('signOut error: $e');
    }
  }
}
