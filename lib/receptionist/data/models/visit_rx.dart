import '../../../core/models/visit_vitals.dart';

enum VisitSource { online, walkin }

enum VisitStatus {
  booked,
  waiting,
  inConsultation,
  completed,
  cancelled,
  noShow,
}

class VisitRx {
  final String id;
  final String patientId;
  final String patientName;
  final String phone;
  final String ageLabel;
  final String gender;
  final String doctorId;
  final String doctorName;
  final String date; // yyyy-MM-dd
  final VisitSource source;
  final String? appointmentId; // online only
  final DateTime? slotStart; // online only
  final DateTime? checkInAt;
  final int tokenNo;
  final VisitStatus status;
  final bool isUrgent;
  final String? reason;
  final String? cancelReason;
  final VisitVitals? vitals;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  const VisitRx({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.phone,
    required this.ageLabel,
    required this.gender,
    required this.doctorId,
    required this.doctorName,
    required this.date,
    required this.source,
    this.appointmentId,
    this.slotStart,
    this.checkInAt,
    required this.tokenNo,
    this.status = VisitStatus.waiting,
    this.isUrgent = false,
    this.reason,
    this.cancelReason,
    this.vitals,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isWaiting => status == VisitStatus.waiting;
  bool get isBooked => status == VisitStatus.booked;
  bool get isInConsultation => status == VisitStatus.inConsultation;
  bool get isCompleted => status == VisitStatus.completed;
  bool get isCancelled => status == VisitStatus.cancelled;
  bool get isNoShow => status == VisitStatus.noShow;

  VisitRx copyWith({
    String? id,
    String? patientId,
    String? patientName,
    String? phone,
    String? ageLabel,
    String? gender,
    String? doctorId,
    String? doctorName,
    String? date,
    VisitSource? source,
    String? appointmentId,
    DateTime? slotStart,
    DateTime? checkInAt,
    int? tokenNo,
    VisitStatus? status,
    bool? isUrgent,
    String? reason,
    String? cancelReason,
    VisitVitals? vitals,
    String? createdBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return VisitRx(
      id: id ?? this.id,
      patientId: patientId ?? this.patientId,
      patientName: patientName ?? this.patientName,
      phone: phone ?? this.phone,
      ageLabel: ageLabel ?? this.ageLabel,
      gender: gender ?? this.gender,
      doctorId: doctorId ?? this.doctorId,
      doctorName: doctorName ?? this.doctorName,
      date: date ?? this.date,
      source: source ?? this.source,
      appointmentId: appointmentId ?? this.appointmentId,
      slotStart: slotStart ?? this.slotStart,
      checkInAt: checkInAt ?? this.checkInAt,
      tokenNo: tokenNo ?? this.tokenNo,
      status: status ?? this.status,
      isUrgent: isUrgent ?? this.isUrgent,
      reason: reason ?? this.reason,
      cancelReason: cancelReason ?? this.cancelReason,
      vitals: vitals ?? this.vitals,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value.runtimeType.toString() == 'Timestamp') {
      try {
        return (value as dynamic).toDate() as DateTime;
      } catch (_) {}
    }
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'patientId': patientId,
        'patientName': patientName,
        'phone': phone,
        'ageLabel': ageLabel,
        'gender': gender,
        'doctorId': doctorId,
        'doctorName': doctorName,
        'date': date,
        'source': source.name,
        'appointmentId': appointmentId,
        'slotStart': slotStart?.toIso8601String(),
        'checkInAt': checkInAt?.toIso8601String(),
        'tokenNo': tokenNo,
        'status': status.name,
        'isUrgent': isUrgent,
        'reason': reason,
        'cancelReason': cancelReason,
        if (vitals != null) 'vitals': vitals!.toJson(),
        'createdBy': createdBy,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory VisitRx.fromJson(Map<String, dynamic> json) => VisitRx(
        id: json['id'] as String? ?? '',
        patientId: json['patientId'] as String? ?? '',
        patientName: json['patientName'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        ageLabel: json['ageLabel'] as String? ?? '',
        gender: json['gender'] as String? ?? '',
        doctorId: json['doctorId'] as String? ?? '',
        doctorName: json['doctorName'] as String? ?? '',
        date: json['date'] as String? ?? '',
        source: VisitSource.values.firstWhere(
          (s) => s.name == json['source'],
          orElse: () => VisitSource.walkin,
        ),
        appointmentId: json['appointmentId'] as String?,
        slotStart: _parseDate(json['slotStart']),
        checkInAt: _parseDate(json['checkInAt']),
        tokenNo: (json['tokenNo'] as num?)?.toInt() ?? 1,
        status: VisitStatus.values.firstWhere(
          (s) => s.name == json['status'],
          orElse: () => VisitStatus.waiting,
        ),
        isUrgent: json['isUrgent'] as bool? ?? false,
        reason: json['reason'] as String?,
        cancelReason: json['cancelReason'] as String?,
        vitals: json['vitals'] is Map
            ? VisitVitals.fromJson(
                Map<String, dynamic>.from(json['vitals'] as Map),
              )
            : null,
        createdBy: json['createdBy'] as String? ?? 'reception',
        createdAt: _parseDate(json['createdAt']) ?? DateTime.now(),
        updatedAt: _parseDate(json['updatedAt']) ?? DateTime.now(),
      );
}
