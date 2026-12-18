import '../data/doctors_data.dart';
import 'doctor_model.dart';

/// Status of an appointment.
enum AppointmentStatus { pending, confirmed, completed, cancelled, noShow }

/// Represents an appointment booked by a patient.
class Appointment {
  final String id;
  final String bookingRef;
  final Doctor doctor;
  final DateTime dateTime;
  final String locationName;
  final String locationAddress;
  final String mapUrl;
  final String? reasonForVisit;
  final AppointmentStatus status;
  final String? cancelReason;
  final bool hasPrescription;
  final String patientName;
  final String patientPhone;

  const Appointment({
    required this.id,
    required this.bookingRef,
    required this.doctor,
    required this.dateTime,
    required this.locationName,
    required this.locationAddress,
    this.mapUrl = '',
    this.reasonForVisit,
    this.status = AppointmentStatus.confirmed,
    this.cancelReason,
    this.hasPrescription = false,
    required this.patientName,
    this.patientPhone = '',
  });

  static const Duration pastGraceWindow = Duration(hours: 2);

  /// True when the appointment is closed by doctor/staff action
  /// (`completed`, `cancelled`, `noShow`) OR when its scheduled time
  /// has passed beyond [pastGraceWindow].
  bool isEffectivelyPast({DateTime? now}) {
    final isClosedStatus = status == AppointmentStatus.completed ||
        status == AppointmentStatus.cancelled ||
        status == AppointmentStatus.noShow;
    if (isClosedStatus) return true;
    final cutoff = (now ?? DateTime.now()).subtract(pastGraceWindow);
    return dateTime.isBefore(cutoff);
  }

  /// True when the appointment is still active (`pending` or `confirmed`)
  /// and has not yet passed into [isEffectivelyPast].
  bool isEffectivelyUpcoming({DateTime? now}) {
    if (isEffectivelyPast(now: now)) return false;
    return status == AppointmentStatus.confirmed ||
        status == AppointmentStatus.pending;
  }

  Appointment copyWith({
    String? id,
    String? bookingRef,
    Doctor? doctor,
    DateTime? dateTime,
    String? locationName,
    String? locationAddress,
    String? mapUrl,
    String? reasonForVisit,
    AppointmentStatus? status,
    String? cancelReason,
    bool? hasPrescription,
    String? patientName,
    String? patientPhone,
  }) {
    return Appointment(
      id: id ?? this.id,
      bookingRef: bookingRef ?? this.bookingRef,
      doctor: doctor ?? this.doctor,
      dateTime: dateTime ?? this.dateTime,
      locationName: locationName ?? this.locationName,
      locationAddress: locationAddress ?? this.locationAddress,
      mapUrl: mapUrl ?? this.mapUrl,
      reasonForVisit: reasonForVisit ?? this.reasonForVisit,
      status: status ?? this.status,
      cancelReason: cancelReason ?? this.cancelReason,
      hasPrescription: hasPrescription ?? this.hasPrescription,
      patientName: patientName ?? this.patientName,
      patientPhone: patientPhone ?? this.patientPhone,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'bookingRef': bookingRef,
        'doctorId': doctor.id,
        'doctorName': doctor.name,
        'specialty': doctor.specialty,
        'dateTime': dateTime.toIso8601String(),
        'locationName': locationName,
        'locationAddress': locationAddress,
        'mapUrl': mapUrl,
        'reasonForVisit': reasonForVisit,
        'status': status.name,
        'cancelReason': cancelReason,
        'hasPrescription': hasPrescription,
        'patientName': patientName,
        'patientPhone': patientPhone,
      };

  factory Appointment.fromJson(Map<String, dynamic> json) {
    DateTime parsedDate;
    try {
      parsedDate = DateTime.parse(json['dateTime'] as String);
    } catch (_) {
      parsedDate = DateTime.now();
    }

    final doctorId = json['doctorId'] as String? ?? 'ramprasath';
    final doc = DoctorsData.findById(doctorId) ??
        (doctorId == 'anuradha' ? DoctorsData.anuradha : DoctorsData.ramprasath);

    final statusStr = json['status'] as String? ?? 'confirmed';
    final status = AppointmentStatus.values.firstWhere(
      (s) => s.name.toLowerCase() == statusStr.toLowerCase(),
      orElse: () => AppointmentStatus.confirmed,
    );

    return Appointment(
      id: json['id'] as String? ?? '',
      bookingRef: json['bookingRef'] as String? ?? '',
      doctor: doc,
      dateTime: parsedDate,
      locationName: json['locationName'] as String? ?? '',
      locationAddress: json['locationAddress'] as String? ?? '',
      mapUrl: json['mapUrl'] as String? ?? '',
      reasonForVisit: json['reasonForVisit'] as String?,
      status: status,
      cancelReason: json['cancelReason'] as String?,
      hasPrescription: json['hasPrescription'] as bool? ?? false,
      patientName: json['patientName'] as String? ?? '',
      patientPhone: json['patientPhone'] as String? ?? '',
    );
  }
}
