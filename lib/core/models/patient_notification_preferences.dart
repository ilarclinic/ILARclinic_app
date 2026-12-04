class PatientNotificationPreferences {
  final bool appointmentReminders;
  final bool prescriptionAlerts;
  final bool clinicAnnouncements;
  final DateTime lastUpdated;

  const PatientNotificationPreferences({
    this.appointmentReminders = true,
    this.prescriptionAlerts = true,
    this.clinicAnnouncements = false,
    required this.lastUpdated,
  });

  PatientNotificationPreferences copyWith({
    bool? appointmentReminders,
    bool? prescriptionAlerts,
    bool? clinicAnnouncements,
    DateTime? lastUpdated,
  }) {
    return PatientNotificationPreferences(
      appointmentReminders: appointmentReminders ?? this.appointmentReminders,
      prescriptionAlerts: prescriptionAlerts ?? this.prescriptionAlerts,
      clinicAnnouncements: clinicAnnouncements ?? this.clinicAnnouncements,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }

  Map<String, dynamic> toJson() => {
        'appointmentReminders': appointmentReminders,
        'prescriptionAlerts': prescriptionAlerts,
        'clinicAnnouncements': clinicAnnouncements,
        'lastUpdated': lastUpdated.toIso8601String(),
      };

  factory PatientNotificationPreferences.fromJson(Map<String, dynamic> json) {
    DateTime updated;
    try {
      updated = DateTime.parse(json['lastUpdated'] as String);
    } catch (_) {
      updated = DateTime.now();
    }

    return PatientNotificationPreferences(
      appointmentReminders: json['appointmentReminders'] as bool? ?? true,
      prescriptionAlerts: json['prescriptionAlerts'] as bool? ?? true,
      clinicAnnouncements: json['clinicAnnouncements'] as bool? ?? false,
      lastUpdated: updated,
    );
  }

  factory PatientNotificationPreferences.defaults() {
    return PatientNotificationPreferences(
      appointmentReminders: true,
      prescriptionAlerts: true,
      clinicAnnouncements: false,
      lastUpdated: DateTime.now(),
    );
  }
}
