enum BellCallStatus {
  ringing,
  acknowledged,
  stopped,
}

class BellCallRx {
  final String id;
  final String doctorId;
  final String doctorName;
  final DateTime createdAt;
  final BellCallStatus status;
  final DateTime? acknowledgedAt;
  final String? acknowledgedBy;

  const BellCallRx({
    required this.id,
    required this.doctorId,
    required this.doctorName,
    required this.createdAt,
    this.status = BellCallStatus.ringing,
    this.acknowledgedAt,
    this.acknowledgedBy,
  });

  bool get isRinging => status == BellCallStatus.ringing;

  BellCallRx copyWith({
    String? id,
    String? doctorId,
    String? doctorName,
    DateTime? createdAt,
    BellCallStatus? status,
    DateTime? acknowledgedAt,
    String? acknowledgedBy,
  }) {
    return BellCallRx(
      id: id ?? this.id,
      doctorId: doctorId ?? this.doctorId,
      doctorName: doctorName ?? this.doctorName,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
      acknowledgedAt: acknowledgedAt ?? this.acknowledgedAt,
      acknowledgedBy: acknowledgedBy ?? this.acknowledgedBy,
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
        'doctorId': doctorId,
        'doctorName': doctorName,
        'createdAt': createdAt.toIso8601String(),
        'status': status.name,
        'acknowledgedAt': acknowledgedAt?.toIso8601String(),
        'acknowledgedBy': acknowledgedBy,
      };

  factory BellCallRx.fromJson(Map<String, dynamic> json) => BellCallRx(
        id: json['id'] as String? ?? '',
        doctorId: json['doctorId'] as String? ?? '',
        doctorName: json['doctorName'] as String? ?? '',
        createdAt: _parseDate(json['createdAt']) ?? DateTime.now(),
        status: BellCallStatus.values.firstWhere(
          (s) => s.name == json['status'],
          orElse: () => BellCallStatus.ringing,
        ),
        acknowledgedAt: _parseDate(json['acknowledgedAt']),
        acknowledgedBy: json['acknowledgedBy'] as String?,
      );
}
