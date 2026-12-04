import 'package:flutter_riverpod/flutter_riverpod.dart';

enum UserRole {
  unauthenticated,
  patient,
  receptionist,
  doctor,
  admin,
}

class SessionState {
  final String phone;
  final UserRole role;
  final String name;
  final String uid;

  const SessionState({
    this.phone = '',
    this.role = UserRole.unauthenticated,
    this.name = '',
    this.uid = '',
  });

  bool get isAuthenticated => role != UserRole.unauthenticated;
  bool get isReceptionist => role == UserRole.receptionist;
  bool get isDoctor => role == UserRole.doctor;
  bool get isPatient => role == UserRole.patient;
  bool get isAdmin => role == UserRole.admin;

  SessionState copyWith({
    String? phone,
    UserRole? role,
    String? name,
    String? uid,
  }) {
    return SessionState(
      phone: phone ?? this.phone,
      role: role ?? this.role,
      name: name ?? this.name,
      uid: uid ?? this.uid,
    );
  }
}

class SessionNotifier extends StateNotifier<SessionState> {
  SessionNotifier() : super(const SessionState());

  static const String adminPhone = '9360769576';
  static const String adminPhoneE164 = '+919360769576';

  static const String receptionist1Phone = '9090909090';
  static const String receptionist1PhoneE164 = '+919090909090';

  static const String receptionist2Phone = '2222222222';
  static const String receptionist2PhoneE164 = '+912222222222';

  static const String receptionistPhone = '9876543210';
  static const String receptionistPhoneE164 = '+919876543210';

  static const String drRamprasathPhone = '9999999999';
  static const String drRamprasathPhoneE164 = '+919999999999';

  static const String drAnuradhaPhone = '8888888888';
  static const String drAnuradhaPhoneE164 = '+918888888888';

  static bool isAdminPhone(String rawPhone) {
    final clean = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    return clean == adminPhone || clean.endsWith(adminPhone);
  }

  static bool isReceptionistPhone(String rawPhone) {
    final clean = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    return clean == receptionist1Phone ||
        clean.endsWith(receptionist1Phone) ||
        clean == receptionist2Phone ||
        clean.endsWith(receptionist2Phone) ||
        clean == receptionistPhone ||
        clean.endsWith(receptionistPhone);
  }

  static bool isRamprasathPhone(String rawPhone) {
    final clean = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    return clean == drRamprasathPhone ||
        clean.endsWith(drRamprasathPhone) ||
        clean == '9840011111' ||
        clean.endsWith('9840011111');
  }

  static bool isAnuradhaPhone(String rawPhone) {
    final clean = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    return clean == drAnuradhaPhone ||
        clean.endsWith(drAnuradhaPhone) ||
        clean == '9840022222' ||
        clean.endsWith('9840022222');
  }

  static bool isDoctorPhone(String rawPhone) {
    return isRamprasathPhone(rawPhone) || isAnuradhaPhone(rawPhone);
  }

  static bool isStaffOrAdminPhone(String rawPhone) {
    return isAdminPhone(rawPhone) || isReceptionistPhone(rawPhone) || isDoctorPhone(rawPhone);
  }

  void signIn({required String rawPhone, String? uid, String? name}) {
    final clean = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (isAdminPhone(clean)) {
      state = SessionState(
        phone: adminPhoneE164,
        role: UserRole.admin,
        name: 'Clinic Admin',
        uid: uid ?? '',
      );
    } else if (clean == receptionist1Phone || clean.endsWith(receptionist1Phone)) {
      state = SessionState(
        phone: receptionist1PhoneE164,
        role: UserRole.receptionist,
        name: 'Receptionist 1',
        uid: uid ?? '',
      );
    } else if (clean == receptionist2Phone || clean.endsWith(receptionist2Phone)) {
      state = SessionState(
        phone: receptionist2PhoneE164,
        role: UserRole.receptionist,
        name: 'Receptionist 2',
        uid: uid ?? '',
      );
    } else if (clean == receptionistPhone || clean.endsWith(receptionistPhone)) {
      state = SessionState(
        phone: receptionistPhoneE164,
        role: UserRole.receptionist,
        name: 'Receptionist',
        uid: uid ?? '',
      );
    } else if (isRamprasathPhone(clean)) {
      state = SessionState(
        phone: drRamprasathPhoneE164,
        role: UserRole.doctor,
        name: 'Dr. D. R. Ramprasath',
        uid: (uid != null && uid.isNotEmpty) ? uid : 'ramprasath',
      );
    } else if (isAnuradhaPhone(clean)) {
      state = SessionState(
        phone: drAnuradhaPhoneE164,
        role: UserRole.doctor,
        name: 'Dr. L. V. Anuradha',
        uid: (uid != null && uid.isNotEmpty) ? uid : 'anuradha',
      );
    } else {
      state = SessionState(
        phone: '+91$clean',
        role: UserRole.patient,
        name: name ?? 'Patient',
        uid: uid ?? '',
      );
    }
  }

  void signOut() {
    state = const SessionState();
  }
}

final sessionProvider = StateNotifierProvider<SessionNotifier, SessionState>((ref) {
  return SessionNotifier();
});

