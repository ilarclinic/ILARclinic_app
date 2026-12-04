enum PaperSize {
  a4,
  a5,
  receipt80mm,
}

class StaffSettings {
  final String? defaultDoctorId;
  final PaperSize paperSize;
  final bool includeLogo;
  final bool notifySound;
  final String defaultQueueView; // 'all', 'waiting', 'booked'
  final List<String> customSmsTemplates;

  const StaffSettings({
    this.defaultDoctorId,
    this.paperSize = PaperSize.a4,
    this.includeLogo = true,
    this.notifySound = true,
    this.defaultQueueView = 'all',
    this.customSmsTemplates = const [],
  });

  StaffSettings copyWith({
    String? defaultDoctorId,
    PaperSize? paperSize,
    bool? includeLogo,
    bool? notifySound,
    String? defaultQueueView,
    List<String>? customSmsTemplates,
  }) {
    return StaffSettings(
      defaultDoctorId: defaultDoctorId ?? this.defaultDoctorId,
      paperSize: paperSize ?? this.paperSize,
      includeLogo: includeLogo ?? this.includeLogo,
      notifySound: notifySound ?? this.notifySound,
      defaultQueueView: defaultQueueView ?? this.defaultQueueView,
      customSmsTemplates: customSmsTemplates ?? this.customSmsTemplates,
    );
  }
}

class StaffRx {
  final String id;
  final String name;
  final String phone;
  final String role;
  final String language;
  final StaffSettings settings;

  const StaffRx({
    required this.id,
    required this.name,
    required this.phone,
    this.role = 'Receptionist',
    this.language = 'English',
    this.settings = const StaffSettings(),
  });

  StaffRx copyWith({
    String? id,
    String? name,
    String? phone,
    String? role,
    String? language,
    StaffSettings? settings,
  }) {
    return StaffRx(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      language: language ?? this.language,
      settings: settings ?? this.settings,
    );
  }
}

