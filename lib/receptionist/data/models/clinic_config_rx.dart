class ClinicInfo {
  final String name;
  final String address;
  final String phone;
  final String email;
  final String logoAsset;

  const ClinicInfo({
    this.name = 'ILAR Clinic',
    this.address = 'No. 12, Gandhi Road, Alwarpet, Chennai 600018',
    this.phone = '+91 95660 24185',
    this.email = 'ilarclinic@gmail.com',
    this.logoAsset = 'assets/logo/ilar_clinic_logo_png_192x192.png',
  });
}

class DoctorConfig {
  final String id;
  final String name;
  final String specialty;
  final String specialtySubtitle;
  final bool isActive;
  final String photoAsset;

  const DoctorConfig({
    required this.id,
    required this.name,
    required this.specialty,
    required this.specialtySubtitle,
    this.isActive = true,
    this.photoAsset = '',
  });
}

class ClinicFees {
  final double registration;
  final double consultationOrthopaedics;
  final double consultationGynaecology;
  final double procedure;
  final double xray;
  final double others;
  final double admission;

  const ClinicFees({
    this.registration = 200.0,
    this.consultationOrthopaedics = 500.0,
    this.consultationGynaecology = 600.0,
    this.procedure = 300.0,
    this.xray = 400.0,
    this.others = 100.0,
    this.admission = 1000.0,
  });

  double consultationForSpecialty(String specialty) {
    if (specialty.toLowerCase().contains('gyn')) {
      return consultationGynaecology;
    }
    return consultationOrthopaedics;
  }
}

class ClinicConfig {
  final ClinicInfo clinicInfo;
  final List<DoctorConfig> doctors;
  final List<String> surgeryLocations;
  final List<String> procedures;
  final List<String> reasonChips;
  final ClinicFees fees;
  final bool autoRegistrationBill;
  final bool requireDeskConsent;
  final List<String> defaultSmsTemplates;

  const ClinicConfig({
    this.clinicInfo = const ClinicInfo(),
    this.doctors = const [],
    this.surgeryLocations = const [
      'OR-1, Main Surgical Wing',
      'OR-2, Minor OT',
      'Day Care Procedure Room',
      'Apollo Speciality Hospital (Attached)',
    ],
    this.procedures = const [
      'Knee Arthroscopy',
      'Total Knee Replacement',
      'ACL Reconstruction',
      'Shoulder Decompression',
      'C-Section Delivery',
      'Laparoscopic Cystectomy',
      'Diagnostic Hysteroscopy',
      'Wound Debridement & Suturing',
      'Cast Application / Removal',
    ],
    this.reasonChips = const [
      'Knee Pain',
      'Joint Stiffness',
      'Post-Op Follow-up',
      'Routine Consultation',
      'Antenatal Checkup',
      'Pelvic Pain',
      'X-Ray Review',
      'Medication Refill',
    ],
    this.fees = const ClinicFees(),
    this.autoRegistrationBill = true,
    this.requireDeskConsent = true,
    this.defaultSmsTemplates = const [
      'ILAR Clinic: Dr. {doctorName} is unavailable on {date}. Please reschedule your appointment. Call {clinicPhone}.',
      'ILAR Clinic: Dr. {doctorName} is running approximately {minutes} mins late today. Thank you for your patience.',
      'ILAR Clinic: Your appointment with Dr. {doctorName} is confirmed for {date}. Call {clinicPhone} for queries.',
      'ILAR Clinic: Your procedure with Dr. {doctorName} is scheduled on {date} at {location}. Call {clinicPhone} for queries.',
    ],
  });

  ClinicConfig copyWith({
    ClinicInfo? clinicInfo,
    List<DoctorConfig>? doctors,
    List<String>? surgeryLocations,
    List<String>? procedures,
    List<String>? reasonChips,
    ClinicFees? fees,
    bool? autoRegistrationBill,
    bool? requireDeskConsent,
    List<String>? defaultSmsTemplates,
  }) {
    return ClinicConfig(
      clinicInfo: clinicInfo ?? this.clinicInfo,
      doctors: doctors ?? this.doctors,
      surgeryLocations: surgeryLocations ?? this.surgeryLocations,
      procedures: procedures ?? this.procedures,
      reasonChips: reasonChips ?? this.reasonChips,
      fees: fees ?? this.fees,
      autoRegistrationBill: autoRegistrationBill ?? this.autoRegistrationBill,
      requireDeskConsent: requireDeskConsent ?? this.requireDeskConsent,
      defaultSmsTemplates: defaultSmsTemplates ?? this.defaultSmsTemplates,
    );
  }
}

