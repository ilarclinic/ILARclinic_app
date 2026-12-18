/// Live clinic contact, reception desk, and support configuration stored in
/// Firestore `clinic_config/clinic_info` and managed in real time by Admin.
class ClinicInfoConfig {
  final String clinicEmail;
  final String whatsappPhone;
  final String receptionPhone;
  final String altReceptionPhone;
  final String timings;
  final String address;
  final String websiteUrl;
  final String supportNote;
  final bool showWhatsappSupport;
  final bool showCallDesk;

  const ClinicInfoConfig({
    this.clinicEmail = 'contact@ilarclinic.com',
    this.whatsappPhone = '+91 95660 24185',
    this.receptionPhone = '+91 95660 24185',
    this.altReceptionPhone = '',
    this.timings = 'Mon - Sat: 10:00 AM - 9:00 PM\nSunday: Closed (Leave)',
    this.address =
        '106, 105/1, BB Rd, opp. Aavin Parlour, Chinnaiyan Colony, Perambur, Chennai 600011',
    this.websiteUrl = 'https://ilarclinic.com',
    this.supportNote =
        'Reach our reception desk for appointments, billing, or clinical support.',
    this.showWhatsappSupport = true,
    this.showCallDesk = true,
  });

  factory ClinicInfoConfig.fromJson(Map<String, dynamic> json) {
    const defaults = ClinicInfoConfig();
    String nonEmpty(dynamic v, String fallback) {
      final s = v?.toString().trim() ?? '';
      return s.isNotEmpty ? s : fallback;
    }

    return ClinicInfoConfig(
      clinicEmail:
          nonEmpty(json['email'] ?? json['clinicEmail'], defaults.clinicEmail),
      whatsappPhone: nonEmpty(
        json['whatsappPhone'] ?? json['receptionPhone'] ?? json['phone'],
        defaults.whatsappPhone,
      ),
      receptionPhone: nonEmpty(
        json['receptionPhone'] ?? json['phone'],
        defaults.receptionPhone,
      ),
      altReceptionPhone:
          nonEmpty(json['altPhone'], defaults.altReceptionPhone),
      timings: nonEmpty(json['timings'], defaults.timings),
      address: nonEmpty(json['address'], defaults.address),
      websiteUrl: nonEmpty(json['websiteUrl'], defaults.websiteUrl),
      supportNote: nonEmpty(json['supportNote'], defaults.supportNote),
      showWhatsappSupport: json['showWhatsappSupport'] as bool? ?? true,
      showCallDesk: json['showCallDesk'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'email': clinicEmail,
        'clinicEmail': clinicEmail,
        'whatsappPhone': whatsappPhone,
        'receptionPhone': receptionPhone,
        'phone': receptionPhone,
        'altPhone': altReceptionPhone,
        'timings': timings,
        'address': address,
        'websiteUrl': websiteUrl,
        'supportNote': supportNote,
        'showWhatsappSupport': showWhatsappSupport,
        'showCallDesk': showCallDesk,
      };

  ClinicInfoConfig copyWith({
    String? clinicEmail,
    String? whatsappPhone,
    String? receptionPhone,
    String? altReceptionPhone,
    String? timings,
    String? address,
    String? websiteUrl,
    String? supportNote,
    bool? showWhatsappSupport,
    bool? showCallDesk,
  }) {
    return ClinicInfoConfig(
      clinicEmail: clinicEmail ?? this.clinicEmail,
      whatsappPhone: whatsappPhone ?? this.whatsappPhone,
      receptionPhone: receptionPhone ?? this.receptionPhone,
      altReceptionPhone: altReceptionPhone ?? this.altReceptionPhone,
      timings: timings ?? this.timings,
      address: address ?? this.address,
      websiteUrl: websiteUrl ?? this.websiteUrl,
      supportNote: supportNote ?? this.supportNote,
      showWhatsappSupport: showWhatsappSupport ?? this.showWhatsappSupport,
      showCallDesk: showCallDesk ?? this.showCallDesk,
    );
  }
}

/// A single editable section inside Privacy Policy, Data Usage, or Terms.
class LegalSectionItem {
  final String title;
  final String body;

  const LegalSectionItem({
    required this.title,
    required this.body,
  });

  factory LegalSectionItem.fromJson(Map<String, dynamic> json) {
    return LegalSectionItem(
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'body': body,
      };

  LegalSectionItem copyWith({String? title, String? body}) {
    return LegalSectionItem(
      title: title ?? this.title,
      body: body ?? this.body,
    );
  }
}

/// Non-destructive legal documents configuration stored in `clinic_config/legal_documents`.
/// Always falls back to the complete existing default sections so existing text is never lost.
class LegalDocumentsConfig {
  final String lastUpdated;
  final String guaranteeTitle;
  final String guaranteeBody;
  final List<LegalSectionItem> privacySections;
  final List<LegalSectionItem> dataUsageSections;
  final List<LegalSectionItem> termsSections;

  const LegalDocumentsConfig({
    this.lastUpdated = 'December 2026',
    this.guaranteeTitle = 'Firebase Security & Zero-AI Guarantee',
    this.guaranteeBody =
        'Your medical records, vitals, prescriptions, and bills are stored securely inside Google Firebase (encrypted in transit and at rest). Your health data is NEVER used for AI/ML training, advertising, or third-party sharing — it is accessed solely by the ILAR Clinic doctor you are consulting and authorized clinic staff for your care.',
    this.privacySections = defaultPrivacySections,
    this.dataUsageSections = defaultDataUsageSections,
    this.termsSections = defaultTermsSections,
  });

  static const List<LegalSectionItem> defaultPrivacySections = [
    LegalSectionItem(
      title: '1. Who We Are',
      body:
          'ILAR Clinic (Reg. No. CHEN ALL 2020018492), located at 106, 105/1, BB Rd, opp. Aavin Parlour, Chinnaiyan Colony, Perambur, Chennai 600011, operates the ILAR Clinic mobile application to help patients book appointments, view prescriptions, and manage clinic bills.',
    ),
    LegalSectionItem(
      title: '2. Information We Collect',
      body:
          '• Identity & Contact: Full name, mobile phone number (for OTP login and appointment updates), age, gender, and guardian details when applicable.\n'
          '• Clinical & Health Information: Appointment history, vital signs (BP, pulse, SpO2, temperature, weight), complaints, clinical findings, diagnoses, prescribed medicines, and advised procedures.\n'
          '• Billing Records: Clinic invoices, line-item charges, and payment status (Cash, UPI, Card).\n'
          '• Device & App Preferences: Preferred language setting and Firebase Cloud Messaging (FCM) device token for role-specific notifications.',
    ),
    LegalSectionItem(
      title: '3. Strict Doctor-Only Access & Zero AI Training',
      body:
          '• No AI / ML Training: ILAR Clinic does NOT use patient health records, prescriptions, vitals, or personal details to train artificial intelligence or machine learning models.\n'
          '• Consulting Doctor Access Only: Your clinical information is visible strictly to the ILAR Clinic doctor you are consulting (Dr. D. R. Ramprasath or Dr. L. V. Anuradha) and authorized clinic front-desk staff solely for scheduling, consultation, and billing.\n'
          '• No Ads or Data Selling: We never sell, rent, or trade your personal or health data to marketers, data brokers, or third parties.',
    ),
    LegalSectionItem(
      title: '4. Firebase Storage & Security',
      body:
          'All application records are stored on Google Firebase (Cloud Firestore and Firebase Authentication). Data is encrypted in transit using HTTPS/TLS and encrypted at rest by Google Cloud infrastructure. Strict role-based isolation ensures patient accounts cannot access other patients\' or staff notifications and records.',
    ),
    LegalSectionItem(
      title: '5. Essential Service Providers',
      body:
          'We only share minimal required technical data with essential service providers to operate the clinic portal:\n'
          '• Google Firebase (Authentication, Cloud Firestore, Cloud Messaging) for secure storage and notifications.\n'
          '• SMS OTP Provider strictly to deliver your one-time login verification code (never used for marketing).',
    ),
    LegalSectionItem(
      title: '6. Your Rights & Account Deletion',
      body:
          'You may view and export your prescriptions and bills as PDFs anytime, update your profile details, or delete your portal account inside the app under Profile → Delete Account (verified via OTP). If you cannot access the app, email ilarclinic@gmail.com with the subject "Delete my account" and your registered mobile number. Your profile, contact details, and device tokens are deleted within 30 days, while doctor-issued medical & billing records are kept locked as required by Indian medical record regulations.',
    ),
  ];

  static const List<LegalSectionItem> defaultDataUsageSections = [
    LegalSectionItem(
      title: 'Where Your Data Is Stored',
      body:
          'Google Firebase (Cloud Firestore & Auth) with TLS encryption in transit and Google Cloud encryption at rest.',
    ),
    LegalSectionItem(
      title: 'Who Can Access Clinical Data',
      body:
          'Only you, the ILAR Clinic doctor you are consulting, and authorized clinic receptionists for appointments & billing.',
    ),
    LegalSectionItem(
      title: 'Zero AI Training & Zero Ads',
      body:
          '0% used for AI/ML training · 0% third-party advertising · 0% data selling or profiling.',
    ),
    LegalSectionItem(
      title: 'Phone Number Usage',
      body:
          'Used strictly for OTP sign-in verification and clinic appointment/consultation communication.',
    ),
    LegalSectionItem(
      title: 'Notifications & Permissions',
      body:
          'Push notifications alert you only for your own appointments, prescriptions, and bills. PDF sharing uses your device share sheet only when you tap Share PDF.',
    ),
  ];

  static const List<LegalSectionItem> defaultTermsSections = [
    LegalSectionItem(
      title: '1. Medical Emergency Disclaimer',
      body:
          'The ILAR Clinic app is a clinic management and patient portal tool for appointment scheduling, viewing doctor-issued prescriptions, and accessing clinic invoices. It does NOT provide automated medical diagnosis or emergency care. In a medical emergency, immediately call emergency services or visit the nearest hospital casualty ward.',
    ),
    LegalSectionItem(
      title: '2. Eligibility & Guardian Consent',
      body:
          'By signing in and using this app, you confirm that you are at least 18 years old or are the parent/legal guardian consenting on behalf of a minor patient, and that all patient details provided are accurate.',
    ),
    LegalSectionItem(
      title: '3. Appointments, Prescriptions & Billing',
      body:
          '• Appointments are subject to doctor availability and clinic confirmation.\n'
          '• Digital prescriptions are issued only by a registered ILAR Clinic doctor after clinical consultation.\n'
          '• Clinic bills reflect consultation, procedure, imaging, or pharmacy charges recorded by the clinic.',
    ),
    LegalSectionItem(
      title: '4. Data Confidentiality & Acceptable Use',
      body:
          'You agree not to misuse the app, attempt unauthorized access to other patients\' or staff portals, or disrupt clinic services. Your health data remains protected under our Privacy Policy and is never used for AI training.',
    ),
    LegalSectionItem(
      title: '5. Governing Law & Jurisdiction',
      body:
          'These Terms & Conditions are governed by the laws of India, with exclusive jurisdiction in the courts of Chennai, Tamil Nadu.',
    ),
  ];

  factory LegalDocumentsConfig.fromJson(Map<String, dynamic> json) {
    const defaults = LegalDocumentsConfig();

    List<LegalSectionItem> parseList(
      dynamic raw,
      List<LegalSectionItem> fallback,
    ) {
      if (raw is List && raw.isNotEmpty) {
        final parsed = raw
            .whereType<Map>()
            .map((e) => LegalSectionItem.fromJson(Map<String, dynamic>.from(e)))
            .where((e) => e.title.trim().isNotEmpty || e.body.trim().isNotEmpty)
            .toList();
        if (parsed.isNotEmpty) return parsed;
      }
      return fallback;
    }

    String nonEmpty(dynamic v, String fallback) {
      final s = v?.toString().trim() ?? '';
      return s.isNotEmpty ? s : fallback;
    }

    return LegalDocumentsConfig(
      lastUpdated: nonEmpty(json['lastUpdated'], defaults.lastUpdated),
      guaranteeTitle: nonEmpty(json['guaranteeTitle'], defaults.guaranteeTitle),
      guaranteeBody: nonEmpty(json['guaranteeBody'], defaults.guaranteeBody),
      privacySections:
          parseList(json['privacySections'], defaults.privacySections),
      dataUsageSections:
          parseList(json['dataUsageSections'], defaults.dataUsageSections),
      termsSections: parseList(json['termsSections'], defaults.termsSections),
    );
  }

  Map<String, dynamic> toJson() => {
        'lastUpdated': lastUpdated,
        'guaranteeTitle': guaranteeTitle,
        'guaranteeBody': guaranteeBody,
        'privacySections': privacySections.map((e) => e.toJson()).toList(),
        'dataUsageSections': dataUsageSections.map((e) => e.toJson()).toList(),
        'termsSections': termsSections.map((e) => e.toJson()).toList(),
      };

  LegalDocumentsConfig copyWith({
    String? lastUpdated,
    String? guaranteeTitle,
    String? guaranteeBody,
    List<LegalSectionItem>? privacySections,
    List<LegalSectionItem>? dataUsageSections,
    List<LegalSectionItem>? termsSections,
  }) {
    return LegalDocumentsConfig(
      lastUpdated: lastUpdated ?? this.lastUpdated,
      guaranteeTitle: guaranteeTitle ?? this.guaranteeTitle,
      guaranteeBody: guaranteeBody ?? this.guaranteeBody,
      privacySections: privacySections ?? this.privacySections,
      dataUsageSections: dataUsageSections ?? this.dataUsageSections,
      termsSections: termsSections ?? this.termsSections,
    );
  }
}
