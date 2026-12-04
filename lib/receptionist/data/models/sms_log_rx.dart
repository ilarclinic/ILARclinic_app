enum SmsKind { queue, bill, surgery }

enum SmsDeliveryState { opened, markedSent, skipped }

class SmsLogRx {
  final String id;
  final SmsKind kind;
  final String patientId;
  final String phone;
  final String text;
  final SmsDeliveryState state;
  final DateTime createdAt;
  final String createdBy;

  const SmsLogRx({
    required this.id,
    required this.kind,
    required this.patientId,
    required this.phone,
    required this.text,
    required this.state,
    required this.createdAt,
    required this.createdBy,
  });

  SmsLogRx copyWith({
    String? id,
    SmsKind? kind,
    String? patientId,
    String? phone,
    String? text,
    SmsDeliveryState? state,
    DateTime? createdAt,
    String? createdBy,
  }) {
    return SmsLogRx(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      patientId: patientId ?? this.patientId,
      phone: phone ?? this.phone,
      text: text ?? this.text,
      state: state ?? this.state,
      createdAt: createdAt ?? this.createdAt,
      createdBy: createdBy ?? this.createdBy,
    );
  }
}

