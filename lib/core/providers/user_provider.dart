import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/session_persistence_service.dart';

/// User profile information stored in memory.
class UserProfile {
  final String fullName;
  final String phone;
  final DateTime dob;
  final String gender;
  final String? email;
  final bool isFamilyMember;
  final String? guardianName;
  final String? relationship;
  final String bloodGroup;
  final String allergies;
  final String emergencyContact;
  final String city;

  const UserProfile({
    required this.fullName,
    required this.phone,
    required this.dob,
    required this.gender,
    this.email,
    this.isFamilyMember = false,
    this.guardianName,
    this.relationship,
    this.bloodGroup = '',
    this.allergies = '',
    this.emergencyContact = '',
    this.city = 'Chennai',
  });

  static final UserProfile empty = UserProfile(
    fullName: '',
    phone: '',
    dob: DateTime(2000, 1, 1),
    gender: '',
    email: null,
    bloodGroup: '',
    allergies: '',
    emergencyContact: '',
    city: 'Chennai',
  );

  int get age {
    final now = DateTime.now();
    int a = now.year - dob.year;
    if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) {
      a--;
    }
    return a > 0 ? a : 0;
  }

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts[0].isEmpty) return 'P';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  UserProfile copyWith({
    String? fullName,
    String? phone,
    DateTime? dob,
    String? gender,
    String? email,
    bool? isFamilyMember,
    String? guardianName,
    String? relationship,
    String? bloodGroup,
    String? allergies,
    String? emergencyContact,
    String? city,
  }) {
    return UserProfile(
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      dob: dob ?? this.dob,
      gender: gender ?? this.gender,
      email: email ?? this.email,
      isFamilyMember: isFamilyMember ?? this.isFamilyMember,
      guardianName: guardianName ?? this.guardianName,
      relationship: relationship ?? this.relationship,
      bloodGroup: bloodGroup ?? this.bloodGroup,
      allergies: allergies ?? this.allergies,
      emergencyContact: emergencyContact ?? this.emergencyContact,
      city: city ?? this.city,
    );
  }
}

class UserNotifier extends StateNotifier<UserProfile> {
  UserNotifier([UserProfile? initialProfile])
      : super(initialProfile ?? UserProfile.empty);

  void updateProfile(UserProfile profile) {
    state = profile;
    unawaited(SessionPersistenceService.saveUserProfile(state));
  }

  void updateFromAuth({
    required String fullName,
    required DateTime dob,
    required String gender,
    String? email,
    bool isFamilyMember = false,
    String? guardianName,
    String? relationship,
  }) {
    state = state.copyWith(
      fullName: fullName,
      dob: dob,
      gender: gender,
      email: email,
      isFamilyMember: isFamilyMember,
      guardianName: guardianName,
      relationship: relationship,
    );
    unawaited(SessionPersistenceService.saveUserProfile(state));
  }

  void reset() {
    state = UserProfile.empty;
  }
}

final initialUserProfileProvider = Provider<UserProfile>((ref) {
  return UserProfile.empty;
});

final userProvider = StateNotifierProvider<UserNotifier, UserProfile>((ref) {
  final initial = ref.watch(initialUserProfileProvider);
  return UserNotifier(initial);
});
