enum SurgeryDateStatus {
  scheduled,
  awaitingReception,
}

enum SurgeryStatus {
  scheduled,
  completed,
  cancelled,
}

enum SurgerySource {
  doctor,
  reception,
}

class SurgeryDateHistoryEntry {
  final DateTime date;
  final String changedBy;
  final DateTime changedAt;

  const SurgeryDateHistoryEntry({
    required this.date,
    required this.changedBy,
    required this.changedAt,
  });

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
        'date': date.toIso8601String(),
        'changedBy': changedBy,
        'changedAt': changedAt.toIso8601String(),
      };

  factory SurgeryDateHistoryEntry.fromJson(Map<String, dynamic> json) =>
      SurgeryDateHistoryEntry(
        date: _parseDate(json['date']) ?? DateTime.now(),
        changedBy: json['changedBy'] as String? ?? '',
        changedAt: _parseDate(json['changedAt']) ?? DateTime.now(),
      );
}

class SurgeryRx {
  final String id;
  final String patientId;
  final String patientName;
  final String phone;
  final String doctorId;
  final String doctorName;
  final String? visitId;
  final String procedureName;
  final String procedureType; // Minor, Major, Elective, Emergency
  final DateTime? surgeryDate;
  final SurgeryDateStatus dateStatus;
  final String location;
  final String? notes;
  final SurgerySource source;
  final SurgeryStatus status;
  final List<SurgeryDateHistoryEntry> dateHistory;
  final DateTime createdAt;
  final String createdBy;
  final DateTime updatedAt;

  const SurgeryRx({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.phone,
    required this.doctorId,
    required this.doctorName,
    this.visitId,
    required this.procedureName,
    required this.procedureType,
    this.surgeryDate,
    required this.dateStatus,
    required this.location,
    this.notes,
    required this.source,
    this.status = SurgeryStatus.scheduled,
    this.dateHistory = const [],
    required this.createdAt,
    required this.createdBy,
    required this.updatedAt,
  });

  bool get isAwaitingDate => dateStatus == SurgeryDateStatus.awaitingReception;
  bool get isScheduled => status == SurgeryStatus.scheduled && dateStatus == SurgeryDateStatus.scheduled;
  bool get isCompleted => status == SurgeryStatus.completed;
  bool get isCancelled => status == SurgeryStatus.cancelled;

  SurgeryRx copyWith({
    String? id,
    String? patientId,
    String? patientName,
    String? phone,
    String? doctorId,
    String? doctorName,
    String? visitId,
    String? procedureName,
    String? procedureType,
    DateTime? surgeryDate,
    SurgeryDateStatus? dateStatus,
    String? location,
    String? notes,
    SurgerySource? source,
    SurgeryStatus? status,
    List<SurgeryDateHistoryEntry>? dateHistory,
    DateTime? createdAt,
    String? createdBy,
    DateTime? updatedAt,
  }) {
    return SurgeryRx(
      id: id ?? this.id,
      patientId: patientId ?? this.patientId,
      patientName: patientName ?? this.patientName,
      phone: phone ?? this.phone,
      doctorId: doctorId ?? this.doctorId,
      doctorName: doctorName ?? this.doctorName,
      visitId: visitId ?? this.visitId,
      procedureName: procedureName ?? this.procedureName,
      procedureType: procedureType ?? this.procedureType,
      surgeryDate: surgeryDate ?? this.surgeryDate,
      dateStatus: dateStatus ?? this.dateStatus,
      location: location ?? this.location,
      notes: notes ?? this.notes,
      source: source ?? this.source,
      status: status ?? this.status,
      dateHistory: dateHistory ?? this.dateHistory,
      createdAt: createdAt ?? this.createdAt,
      createdBy: createdBy ?? this.createdBy,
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
        'doctorId': doctorId,
        'doctorName': doctorName,
        'visitId': visitId,
        'procedureName': procedureName,
        'procedureType': procedureType,
        'surgeryDate': surgeryDate?.toIso8601String(),
        'dateStatus': dateStatus.name,
        'location': location,
        'notes': notes,
        'source': source.name,
        'status': status.name,
        'dateHistory': dateHistory.map((d) => d.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
        'createdBy': createdBy,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory SurgeryRx.fromJson(Map<String, dynamic> json) => SurgeryRx(
        id: json['id'] as String? ?? '',
        patientId: json['patientId'] as String? ?? '',
        patientName: json['patientName'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        doctorId: json['doctorId'] as String? ?? '',
        doctorName: json['doctorName'] as String? ?? '',
        visitId: json['visitId'] as String?,
        procedureName: json['procedureName'] as String? ?? '',
        procedureType: json['procedureType'] as String? ?? 'Minor',
        surgeryDate: _parseDate(json['surgeryDate']),
        dateStatus: SurgeryDateStatus.values.firstWhere(
          (s) => s.name == json['dateStatus'],
          orElse: () => SurgeryDateStatus.scheduled,
        ),
        location: json['location'] as String? ?? '',
        notes: json['notes'] as String?,
        source: SurgerySource.values.firstWhere(
          (s) => s.name == json['source'],
          orElse: () => SurgerySource.reception,
        ),
        status: SurgeryStatus.values.firstWhere(
          (s) => s.name == json['status'],
          orElse: () => SurgeryStatus.scheduled,
        ),
        dateHistory: (json['dateHistory'] as List<dynamic>?)
                ?.map((d) => SurgeryDateHistoryEntry.fromJson(d as Map<String, dynamic>))
                .toList() ??
            [],
        createdAt: _parseDate(json['createdAt']) ?? DateTime.now(),
        createdBy: json['createdBy'] as String? ?? 'staff',
        updatedAt: _parseDate(json['updatedAt']) ?? DateTime.now(),
      );
}
