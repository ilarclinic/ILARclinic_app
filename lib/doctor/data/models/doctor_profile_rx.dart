class DoctorProfileRx {
  final String id;
  final String name;
  final String specialty;
  final String specialtyGroup; // 'ortho' or 'gynae'
  final String qualifications;
  final String registrationNo;
  final String signatureImage;
  final String photoAsset;
  final double defaultConsultationFee;
  final List<String> builtInProcedures;

  const DoctorProfileRx({
    required this.id,
    required this.name,
    required this.specialty,
    required this.specialtyGroup,
    required this.qualifications,
    required this.registrationNo,
    this.signatureImage = '',
    required this.photoAsset,
    required this.defaultConsultationFee,
    this.builtInProcedures = const [],
  });

  bool get isOrtho => specialtyGroup == 'ortho';
  bool get isGynae => specialtyGroup == 'gynae';

  DoctorProfileRx copyWith({
    String? id,
    String? name,
    String? specialty,
    String? specialtyGroup,
    String? qualifications,
    String? registrationNo,
    String? signatureImage,
    String? photoAsset,
    double? defaultConsultationFee,
    List<String>? builtInProcedures,
  }) {
    return DoctorProfileRx(
      id: id ?? this.id,
      name: name ?? this.name,
      specialty: specialty ?? this.specialty,
      specialtyGroup: specialtyGroup ?? this.specialtyGroup,
      qualifications: qualifications ?? this.qualifications,
      registrationNo: registrationNo ?? this.registrationNo,
      signatureImage: signatureImage ?? this.signatureImage,
      photoAsset: photoAsset ?? this.photoAsset,
      defaultConsultationFee:
          defaultConsultationFee ?? this.defaultConsultationFee,
      builtInProcedures: builtInProcedures ?? this.builtInProcedures,
    );
  }

  String get qualification => qualifications;
  String get specialtyTitle => specialty;
  String get registrationNumber => registrationNo;
  String get signatureText => name;

  static const List<DoctorProfileRx> defaultDoctors = [
    DoctorProfileRx(
      id: 'ramprasath',
      name: 'Dr. D. R. Ramprasath',
      specialty: 'Orthopaedics & Joint Replacement',
      specialtyGroup: 'ortho',
      qualifications: 'MBBS, MS (Ortho), D.Ortho',
      registrationNo: 'TN-78945',
      signatureImage: 'assets/signatures/dr_ramprasath_sig.png',
      photoAsset: 'assets/docphoto/ramprasathpfp.jpeg',
      defaultConsultationFee: 500.0,
      builtInProcedures: [
        'Knee Arthroscopy',
        'Total Knee Replacement (TKR)',
        'ACL Reconstruction',
        'Shoulder Arthroscopy & Decompression',
        'Fracture Reduction & POP Cast',
        'Intra-articular Joint Injection',
        'Carpal Tunnel Release',
        'Implant Removal',
      ],
    ),
    DoctorProfileRx(
      id: 'anuradha',
      name: 'Dr. L. V. Anuradha',
      specialty: 'Obstetrics & High-Risk Pregnancy Care',
      specialtyGroup: 'gynae',
      qualifications: 'MBBS, DGO, DNB (OG), DRM (Germany)',
      registrationNo: 'TN-65412',
      signatureImage: 'assets/signatures/dr_anuradha_sig.png',
      photoAsset: 'assets/docphoto/anuradhapfp.jpeg',
      defaultConsultationFee: 600.0,
      builtInProcedures: [
        'Normal Vaginal Delivery (NVD)',
        'Caesarean Section (LSCS)',
        'Diagnostic Hysteroscopy',
        'Laparoscopic Cystectomy',
        'Total Laparoscopic Hysterectomy (TLH)',
        'Dilatation & Curettage (D&C)',
        'Cervical Cerclage (Encirclage)',
        'PAP Smear & Colposcopy',
      ],
    ),
  ];
}

