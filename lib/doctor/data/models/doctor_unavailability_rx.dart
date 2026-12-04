class DoctorUnavailabilityRx {
  final String id;
  final String doctorId;
  final String doctorName;
  final String date; // YYYY-MM-DD
  final String reason;
  final bool closeBooking;
  final bool cancelAppointments;
  final DateTime createdAt;

  const DoctorUnavailabilityRx({
    required this.id,
    required this.doctorId,
    required this.doctorName,
    required this.date,
    this.reason = 'Doctor unavailable',
    this.closeBooking = true,
    this.cancelAppointments = false,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'doctorId': doctorId,
        'doctorName': doctorName,
        'date': date,
        'reason': reason,
        'closeBooking': closeBooking,
        'cancelAppointments': cancelAppointments,
        'createdAt': createdAt.toIso8601String(),
      };

  factory DoctorUnavailabilityRx.fromJson(Map<String, dynamic> json) {
    DateTime parsedCreatedAt;
    try {
      parsedCreatedAt = DateTime.parse(json['createdAt'] as String);
    } catch (_) {
      parsedCreatedAt = DateTime.now();
    }

    return DoctorUnavailabilityRx(
      id: json['id'] as String? ?? '',
      doctorId: json['doctorId'] as String? ?? '',
      doctorName: json['doctorName'] as String? ?? '',
      date: json['date'] as String? ?? '',
      reason: json['reason'] as String? ?? 'Doctor unavailable',
      closeBooking: json['closeBooking'] as bool? ?? true,
      cancelAppointments: json['cancelAppointments'] as bool? ?? false,
      createdAt: parsedCreatedAt,
    );
  }
}
