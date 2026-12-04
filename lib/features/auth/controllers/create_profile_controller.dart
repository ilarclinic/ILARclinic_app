import 'package:flutter/foundation.dart';
import '../../backend/auth_service.dart';

/// Data transfer object holding user profile details.
class ProfileData {
  final String fullName;
  final DateTime dob;
  final String gender;
  final String? email;
  final bool isFamilyMember;
  final String? guardianName;
  final String? relationship;

  const ProfileData({
    required this.fullName,
    required this.dob,
    required this.gender,
    this.email,
    required this.isFamilyMember,
    this.guardianName,
    this.relationship,
  });

  Map<String, dynamic> toMap() {
    return {
      'fullName': fullName,
      'dob': dob.toIso8601String(),
      'gender': gender,
      'email': email,
      'isFamilyMember': isFamilyMember,
      'guardianName': guardianName,
      'relationship': relationship,
    };
  }
}

/// Create Profile controller — powered by Firebase Firestore.
///
/// Saves patient profile to Firestore (/users and /patients) on registration.
class CreateProfileController {
  /// Saves the user's profile to Cloud Firestore backend.
  Future<void> saveProfile({
    required ProfileData data,
    String phone = '',
  }) async {
    debugPrint('Saving profile to Firebase: ${data.toMap()}');
    final authService = AuthService();
    await authService.savePatientProfile(data: data, phone: phone);
  }
}
