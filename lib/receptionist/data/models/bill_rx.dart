enum BillCategory {
  registration,
  consultation,
  medicine,
  procedure,
  xray,
  surgery,
  others,
}

extension BillCategoryExt on BillCategory {
  String get displayName {
    switch (this) {
      case BillCategory.registration:
        return 'Registration';
      case BillCategory.consultation:
        return 'Consultation';
      case BillCategory.medicine:
        return 'Medicine';
      case BillCategory.procedure:
        return 'Procedure';
      case BillCategory.xray:
        return 'X-Ray';
      case BillCategory.surgery:
        return 'Surgery';
      case BillCategory.others:
        return 'Others';
    }
  }

  String get fullTitle {
    switch (this) {
      case BillCategory.registration:
        return 'First Visit Registration';
      case BillCategory.consultation:
        return 'Consultation Fees';
      case BillCategory.medicine:
        return 'Pharmacy & Medicines';
      case BillCategory.procedure:
        return 'Minor Procedures & Dressing';
      case BillCategory.xray:
        return 'X-Ray & Radiology';
      case BillCategory.surgery:
        return 'Surgery & OT Charges';
      case BillCategory.others:
        return 'Other Clinical Services';
    }
  }
}

enum PaymentStatus {
  pending,
  paid,
}

enum PaymentMethod {
  cash,
  upi,
  card,
}

class BillLineItem {
  final String id;
  final BillCategory category;
  final String name;
  final double amount;
  final bool isCustom;

  const BillLineItem({
    required this.id,
    required this.category,
    required this.name,
    required this.amount,
    this.isCustom = false,
  });

  BillLineItem copyWith({
    String? id,
    BillCategory? category,
    String? name,
    double? amount,
    bool? isCustom,
  }) {
    return BillLineItem(
      id: id ?? this.id,
      category: category ?? this.category,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      isCustom: isCustom ?? this.isCustom,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category.name,
        'name': name,
        'amount': amount,
        'isCustom': isCustom,
      };

  factory BillLineItem.fromJson(dynamic raw) {
    final json = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    return BillLineItem(
      id: json['id']?.toString() ?? '',
      category: BillCategory.values.firstWhere(
        (c) => c.name == json['category']?.toString(),
        orElse: () => BillCategory.others,
      ),
      name: json['name']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      isCustom: json['isCustom'] == true,
    );
  }
}

class BillRx {
  final String id; // BILL-yyyyMMdd-001
  final String? visitId;
  final String? prescriptionId;
  final String patientId;
  final String patientName;
  final String patientPhone;
  final String doctorName;
  final String doctorSpecialty;
  final String date; // yyyy-MM-dd
  final List<BillLineItem> items;
  final double totalAmount;
  final PaymentStatus paymentStatus;
  final PaymentMethod? paymentMethod;
  final DateTime? paidAt;
  final bool isPreConsultation;
  final bool isSeenByReceptionist;
  final DateTime createdAt;
  final String createdByRole; // 'doctor' | 'receptionist'
  final String billSource; // 'rx_generated' | 'doctor_manual' | 'receptionist_created'
  final String reviewStatus; // 'none' | 'pending_review' | 'approved' | 'rejected'
  final String? rejectionReason;
  final bool storedInPatient;
  final bool sentToPatient;

  const BillRx({
    required this.id,
    this.visitId,
    this.prescriptionId,
    required this.patientId,
    required this.patientName,
    required this.patientPhone,
    required this.doctorName,
    required this.doctorSpecialty,
    required this.date,
    required this.items,
    required this.totalAmount,
    this.paymentStatus = PaymentStatus.pending,
    this.paymentMethod,
    this.paidAt,
    this.isPreConsultation = false,
    this.isSeenByReceptionist = true,
    required this.createdAt,
    this.createdByRole = 'doctor',
    this.billSource = 'rx_generated',
    this.reviewStatus = 'none',
    this.rejectionReason,
    this.storedInPatient = true,
    this.sentToPatient = false,
  });

  bool get isPaid => paymentStatus == PaymentStatus.paid;
  bool get isPending => paymentStatus == PaymentStatus.pending;
  bool get isPendingReview => reviewStatus == 'pending_review';
  bool get isApproved => reviewStatus == 'approved';
  bool get isRejected => reviewStatus == 'rejected';

  BillRx copyWith({
    String? id,
    String? visitId,
    String? prescriptionId,
    String? patientId,
    String? patientName,
    String? patientPhone,
    String? doctorName,
    String? doctorSpecialty,
    String? date,
    List<BillLineItem>? items,
    double? totalAmount,
    PaymentStatus? paymentStatus,
    PaymentMethod? paymentMethod,
    DateTime? paidAt,
    bool? isPreConsultation,
    bool? isSeenByReceptionist,
    DateTime? createdAt,
    String? createdByRole,
    String? billSource,
    String? reviewStatus,
    String? rejectionReason,
    bool? storedInPatient,
    bool? sentToPatient,
  }) {
    return BillRx(
      id: id ?? this.id,
      visitId: visitId ?? this.visitId,
      prescriptionId: prescriptionId ?? this.prescriptionId,
      patientId: patientId ?? this.patientId,
      patientName: patientName ?? this.patientName,
      patientPhone: patientPhone ?? this.patientPhone,
      doctorName: doctorName ?? this.doctorName,
      doctorSpecialty: doctorSpecialty ?? this.doctorSpecialty,
      date: date ?? this.date,
      items: items ?? this.items,
      totalAmount: totalAmount ?? this.totalAmount,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paidAt: paidAt ?? this.paidAt,
      isPreConsultation: isPreConsultation ?? this.isPreConsultation,
      isSeenByReceptionist: isSeenByReceptionist ?? this.isSeenByReceptionist,
      createdAt: createdAt ?? this.createdAt,
      createdByRole: createdByRole ?? this.createdByRole,
      billSource: billSource ?? this.billSource,
      reviewStatus: reviewStatus ?? this.reviewStatus,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      storedInPatient: storedInPatient ?? this.storedInPatient,
      sentToPatient: sentToPatient ?? this.sentToPatient,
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
        'visitId': visitId,
        'prescriptionId': prescriptionId,
        'patientId': patientId,
        'patientName': patientName,
        'patientPhone': patientPhone,
        'doctorName': doctorName,
        'doctorSpecialty': doctorSpecialty,
        'date': date,
        'items': items.map((i) => i.toJson()).toList(),
        'totalAmount': totalAmount,
        'paymentStatus': paymentStatus.name,
        'paymentMethod': paymentMethod?.name,
        'paidAt': paidAt?.toIso8601String(),
        'isPreConsultation': isPreConsultation,
        'isSeenByReceptionist': isSeenByReceptionist,
        'createdAt': createdAt.toIso8601String(),
        'createdByRole': createdByRole,
        'billSource': billSource,
        'reviewStatus': reviewStatus,
        'rejectionReason': rejectionReason,
        'storedInPatient': storedInPatient,
        'sentToPatient': sentToPatient,
      };

  factory BillRx.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final itemsList = <BillLineItem>[];
    if (rawItems is List) {
      for (final raw in rawItems) {
        if (raw is Map) {
          try {
            itemsList.add(BillLineItem.fromJson(raw));
          } catch (_) {}
        }
      }
    }

    return BillRx(
      id: json['id']?.toString() ?? '',
      visitId: json['visitId']?.toString(),
      prescriptionId: json['prescriptionId']?.toString(),
      patientId: json['patientId']?.toString() ?? '',
      patientName: json['patientName']?.toString() ?? '',
      patientPhone: json['patientPhone']?.toString() ?? '',
      doctorName: json['doctorName']?.toString() ?? '',
      doctorSpecialty: json['doctorSpecialty']?.toString() ?? '',
      date: json['date']?.toString() ?? '',
      items: itemsList,
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0.0,
      paymentStatus: PaymentStatus.values.firstWhere(
        (s) => s.name == json['paymentStatus']?.toString(),
        orElse: () => PaymentStatus.pending,
      ),
      paymentMethod: json['paymentMethod'] != null
          ? PaymentMethod.values.firstWhere(
              (m) => m.name == json['paymentMethod']?.toString(),
              orElse: () => PaymentMethod.cash,
            )
          : null,
      paidAt: _parseDate(json['paidAt']),
      isPreConsultation: json['isPreConsultation'] as bool? ?? false,
      isSeenByReceptionist: json['isSeenByReceptionist'] as bool? ?? true,
      createdAt: _parseDate(json['createdAt']) ?? DateTime.now(),
      createdByRole: json['createdByRole']?.toString() ?? 'doctor',
      billSource: json['billSource']?.toString() ?? 'rx_generated',
      reviewStatus: json['reviewStatus']?.toString() ?? 'none',
      rejectionReason: json['rejectionReason']?.toString(),
      storedInPatient: json['storedInPatient'] as bool? ?? true,
      sentToPatient: json['sentToPatient'] as bool? ?? false,
    );
  }
}
