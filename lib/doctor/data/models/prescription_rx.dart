class PrescribedMedicineRx {
  final String id;
  final String drugName;
  final String genericComposition;
  final String form; // 'Tablet', 'Capsule', 'Syrup', 'Injection', 'Ointment'
  final String strength; // '650 mg', '500 mg'
  final String frequency; // '1-0-1', '1-1-1', '1-0-0', '0-0-1', 'SOS'
  final String duration; // '3 days', '5 days', '1 week', '1 month'
  final String foodRelation; // 'After food', 'Before food', 'With food'
  final String? instructions;
  final String dosage;
  final double pricePerUnit;

  const PrescribedMedicineRx({
    this.id = '',
    String? drugName,
    String? brandName,
    this.genericComposition = '',
    this.form = 'Tablet',
    this.strength = '',
    this.frequency = '1-0-1',
    this.duration = '5 days',
    String? foodRelation,
    String? timing,
    this.instructions,
    this.dosage = '1 tablet',
    this.pricePerUnit = 10.0,
  })  : drugName = drugName ?? brandName ?? '',
        foodRelation = foodRelation ?? timing ?? 'After food';

  String get brandName => drugName;
  String get timing => foodRelation;

  Map<String, dynamic> toJson() => {
        'id': id,
        'drugName': drugName,
        'genericComposition': genericComposition,
        'form': form,
        'strength': strength,
        'frequency': frequency,
        'duration': duration,
        'foodRelation': foodRelation,
        'instructions': instructions,
        'dosage': dosage,
        'pricePerUnit': pricePerUnit,
      };

  factory PrescribedMedicineRx.fromJson(Map<String, dynamic> json) =>
      PrescribedMedicineRx(
        id: json['id'] as String? ?? '',
        drugName: json['drugName'] as String? ?? json['brandName'] as String? ?? '',
        genericComposition: json['genericComposition'] as String? ?? '',
        form: json['form'] as String? ?? 'Tablet',
        strength: json['strength'] as String? ?? '',
        frequency: json['frequency'] as String? ?? '1-0-1',
        duration: json['duration'] as String? ?? '5 days',
        foodRelation: json['foodRelation'] as String? ?? json['timing'] as String? ?? 'After food',
        instructions: json['instructions'] as String?,
        dosage: json['dosage'] as String? ?? '1 tablet',
        pricePerUnit: (json['pricePerUnit'] as num?)?.toDouble() ?? 10.0,
      );

  PrescribedMedicineRx copyWith({
    String? id,
    String? drugName,
    String? genericComposition,
    String? form,
    String? strength,
    String? frequency,
    String? duration,
    String? foodRelation,
    String? instructions,
    String? dosage,
    double? pricePerUnit,
  }) {
    return PrescribedMedicineRx(
      id: id ?? this.id,
      drugName: drugName ?? this.drugName,
      genericComposition: genericComposition ?? this.genericComposition,
      form: form ?? this.form,
      strength: strength ?? this.strength,
      frequency: frequency ?? this.frequency,
      duration: duration ?? this.duration,
      foodRelation: foodRelation ?? this.foodRelation,
      instructions: instructions ?? this.instructions,
      dosage: dosage ?? this.dosage,
      pricePerUnit: pricePerUnit ?? this.pricePerUnit,
    );
  }
}

class ObstetricDetailsRx {
  final DateTime? lmp;
  final DateTime? edd;
  final String? gestationalAge;
  final int? gravida;
  final int? para;
  final int? living;
  final int? abortions;
  final String? obstetricHistoryNotes;

  const ObstetricDetailsRx({
    this.lmp,
    this.edd,
    this.gestationalAge,
    this.gravida,
    this.para,
    this.living,
    this.abortions,
    this.obstetricHistoryNotes,
  });

  Map<String, dynamic> toJson() => {
        'lmp': lmp?.toIso8601String(),
        'edd': edd?.toIso8601String(),
        'gestationalAge': gestationalAge,
        'gravida': gravida,
        'para': para,
        'living': living,
        'abortions': abortions,
        'obstetricHistoryNotes': obstetricHistoryNotes,
      };

  factory ObstetricDetailsRx.fromJson(Map<String, dynamic> json) =>
      ObstetricDetailsRx(
        lmp: json['lmp'] != null ? DateTime.tryParse(json['lmp'] as String) : null,
        edd: json['edd'] != null ? DateTime.tryParse(json['edd'] as String) : null,
        gestationalAge: json['gestationalAge'] as String?,
        gravida: json['gravida'] as int?,
        para: json['para'] as int?,
        living: json['living'] as int?,
        abortions: json['abortions'] as int?,
        obstetricHistoryNotes: json['obstetricHistoryNotes'] as String?,
      );
}

class JointExaminationRx {
  final String? joint;
  final String? rangeOfMotion;
  final bool hasSwelling;
  final bool hasTenderness;
  final String? clinicalFindings;

  const JointExaminationRx({
    this.joint,
    this.rangeOfMotion,
    this.hasSwelling = false,
    this.hasTenderness = false,
    this.clinicalFindings,
  });

  Map<String, dynamic> toJson() => {
        'joint': joint,
        'rangeOfMotion': rangeOfMotion,
        'hasSwelling': hasSwelling,
        'hasTenderness': hasTenderness,
        'clinicalFindings': clinicalFindings,
      };

  factory JointExaminationRx.fromJson(Map<String, dynamic> json) =>
      JointExaminationRx(
        joint: json['joint'] as String?,
        rangeOfMotion: json['rangeOfMotion'] as String?,
        hasSwelling: json['hasSwelling'] as bool? ?? false,
        hasTenderness: json['hasTenderness'] as bool? ?? false,
        clinicalFindings: json['clinicalFindings'] as String?,
      );
}

enum PrescriptionStatus {
  draft,
  saved,
  sent,
}

class PrescriptionRx {
  final String id;
  final String visitId;
  final String patientId;
  final String patientName;
  final String patientPhone;
  final String patientAge;
  final String patientGender;
  final String doctorId;
  final String doctorName;
  final String doctorSpecialty;
  final String doctorQualifications;
  final String doctorRegNo;
  final String date; // YYYY-MM-DD
  final String? bp;
  final String? pulse;
  final String? weight;
  final String? temperature;
  final String? spo2;
  final String chiefComplaints;
  final String diagnosis;
  final String? clinicalFindings;
  final String? clinicalNotes;
  final String? medicalHistory;
  final String? surgicalHistory;
  final String? familyHistory;
  final String? menstrualHistory;
  final String? obstetricHistory;
  final ObstetricDetailsRx? obstetricDetails;
  final JointExaminationRx? jointExamination;
  final List<PrescribedMedicineRx> medicines;
  final List<String> investigationsAdvised;
  final String? procedureAdvised;
  final DateTime? procedureTentativeDate;
  final int? followUpDays;
  final String? followUpDate;
  final String? dietInstructions;
  final PrescriptionStatus status;
  final DateTime? sentAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  const PrescriptionRx({
    required this.id,
    required this.visitId,
    required this.patientId,
    required this.patientName,
    required this.patientPhone,
    this.patientAge = '',
    required this.patientGender,
    required this.doctorId,
    required this.doctorName,
    required this.doctorSpecialty,
    this.doctorQualifications = '',
    required this.doctorRegNo,
    this.date = '',
    this.bp,
    this.pulse,
    this.weight,
    this.temperature,
    this.spo2,
    this.chiefComplaints = '',
    required this.diagnosis,
    this.clinicalFindings,
    this.clinicalNotes,
    this.medicalHistory,
    this.surgicalHistory,
    this.familyHistory,
    this.menstrualHistory,
    this.obstetricHistory,
    this.obstetricDetails,
    this.jointExamination,
    this.medicines = const [],
    this.investigationsAdvised = const [],
    this.procedureAdvised,
    this.procedureTentativeDate,
    this.followUpDays,
    this.followUpDate,
    this.dietInstructions,
    this.status = PrescriptionStatus.saved,
    this.sentAt,
    required this.createdAt,
    required this.updatedAt,
  });

  String get patientAgeLabel => patientAge;
  String get doctorQualification => doctorQualifications;
  String get dateYMD => date;
  String? get temp => temperature;
  List<String> get investigations => investigationsAdvised;
  String? get advisedProcedure => procedureAdvised;
  String? get followUpDateText => followUpDate;

  bool get isSent => status == PrescriptionStatus.sent;

  PrescriptionRx copyWith({
    String? id,
    String? visitId,
    String? patientId,
    String? patientName,
    String? patientPhone,
    String? patientAge,
    String? patientGender,
    String? doctorId,
    String? doctorName,
    String? doctorSpecialty,
    String? doctorQualifications,
    String? doctorRegNo,
    String? date,
    String? bp,
    String? pulse,
    String? weight,
    String? temperature,
    String? spo2,
    String? chiefComplaints,
    String? diagnosis,
    String? clinicalFindings,
    String? clinicalNotes,
    String? medicalHistory,
    String? surgicalHistory,
    String? familyHistory,
    String? menstrualHistory,
    String? obstetricHistory,
    ObstetricDetailsRx? obstetricDetails,
    JointExaminationRx? jointExamination,
    List<PrescribedMedicineRx>? medicines,
    List<String>? investigationsAdvised,
    String? procedureAdvised,
    DateTime? procedureTentativeDate,
    int? followUpDays,
    String? followUpDate,
    String? dietInstructions,
    PrescriptionStatus? status,
    DateTime? sentAt,
    bool clearSentAt = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PrescriptionRx(
      id: id ?? this.id,
      visitId: visitId ?? this.visitId,
      patientId: patientId ?? this.patientId,
      patientName: patientName ?? this.patientName,
      patientPhone: patientPhone ?? this.patientPhone,
      patientAge: patientAge ?? this.patientAge,
      patientGender: patientGender ?? this.patientGender,
      doctorId: doctorId ?? this.doctorId,
      doctorName: doctorName ?? this.doctorName,
      doctorSpecialty: doctorSpecialty ?? this.doctorSpecialty,
      doctorQualifications: doctorQualifications ?? this.doctorQualifications,
      doctorRegNo: doctorRegNo ?? this.doctorRegNo,
      date: date ?? this.date,
      bp: bp ?? this.bp,
      pulse: pulse ?? this.pulse,
      weight: weight ?? this.weight,
      temperature: temperature ?? this.temperature,
      spo2: spo2 ?? this.spo2,
      chiefComplaints: chiefComplaints ?? this.chiefComplaints,
      diagnosis: diagnosis ?? this.diagnosis,
      clinicalFindings: clinicalFindings ?? this.clinicalFindings,
      clinicalNotes: clinicalNotes ?? this.clinicalNotes,
      medicalHistory: medicalHistory ?? this.medicalHistory,
      surgicalHistory: surgicalHistory ?? this.surgicalHistory,
      familyHistory: familyHistory ?? this.familyHistory,
      menstrualHistory: menstrualHistory ?? this.menstrualHistory,
      obstetricHistory: obstetricHistory ?? this.obstetricHistory,
      obstetricDetails: obstetricDetails ?? this.obstetricDetails,
      jointExamination: jointExamination ?? this.jointExamination,
      medicines: medicines ?? this.medicines,
      investigationsAdvised: investigationsAdvised ?? this.investigationsAdvised,
      procedureAdvised: procedureAdvised ?? this.procedureAdvised,
      procedureTentativeDate: procedureTentativeDate ?? this.procedureTentativeDate,
      followUpDays: followUpDays ?? this.followUpDays,
      followUpDate: followUpDate ?? this.followUpDate,
      dietInstructions: dietInstructions ?? this.dietInstructions,
      status: status ?? this.status,
      sentAt: clearSentAt ? null : (sentAt ?? this.sentAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'visitId': visitId,
        'patientId': patientId,
        'patientName': patientName,
        'patientPhone': patientPhone,
        'patientAge': patientAge,
        'patientGender': patientGender,
        'doctorId': doctorId,
        'doctorName': doctorName,
        'doctorSpecialty': doctorSpecialty,
        'doctorQualifications': doctorQualifications,
        'doctorRegNo': doctorRegNo,
        'date': date,
        'bp': bp,
        'pulse': pulse,
        'weight': weight,
        'temperature': temperature,
        'spo2': spo2,
        'chiefComplaints': chiefComplaints,
        'diagnosis': diagnosis,
        'clinicalFindings': clinicalFindings,
        'clinicalNotes': clinicalNotes,
        'medicalHistory': medicalHistory,
        'surgicalHistory': surgicalHistory,
        'familyHistory': familyHistory,
        'menstrualHistory': menstrualHistory,
        'obstetricHistory': obstetricHistory,
        'obstetricDetails': obstetricDetails?.toJson(),
        'jointExamination': jointExamination?.toJson(),
        'medicines': medicines.map((m) => m.toJson()).toList(),
        'investigationsAdvised': investigationsAdvised,
        'procedureAdvised': procedureAdvised,
        'procedureTentativeDate': procedureTentativeDate?.toIso8601String(),
        'followUpDays': followUpDays,
        'followUpDate': followUpDate,
        'dietInstructions': dietInstructions,
        'status': status.name,
        'sentAt': sentAt?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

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

  factory PrescriptionRx.fromJson(Map<String, dynamic> json) => PrescriptionRx(
        id: json['id'] as String? ?? '',
        visitId: json['visitId'] as String? ?? '',
        patientId: json['patientId'] as String? ?? '',
        patientName: json['patientName'] as String? ?? '',
        patientPhone: json['patientPhone'] as String? ?? '',
        patientAge: json['patientAge'] as String? ?? '',
        patientGender: json['patientGender'] as String? ?? '',
        doctorId: json['doctorId'] as String? ?? '',
        doctorName: json['doctorName'] as String? ?? '',
        doctorSpecialty: json['doctorSpecialty'] as String? ?? '',
        doctorQualifications: json['doctorQualifications'] as String? ?? '',
        doctorRegNo: json['doctorRegNo'] as String? ?? '',
        date: json['date'] as String? ?? '',
        bp: json['bp'] as String?,
        pulse: json['pulse'] as String?,
        weight: json['weight'] as String?,
        temperature: json['temperature'] as String?,
        spo2: json['spo2'] as String?,
        chiefComplaints: json['chiefComplaints'] as String? ?? '',
        diagnosis: json['diagnosis'] as String? ?? '',
        clinicalFindings: json['clinicalFindings'] as String?,
        clinicalNotes: json['clinicalNotes'] as String?,
        medicalHistory: json['medicalHistory'] as String?,
        surgicalHistory: json['surgicalHistory'] as String?,
        familyHistory: json['familyHistory'] as String?,
        menstrualHistory: json['menstrualHistory'] as String?,
        obstetricHistory: json['obstetricHistory'] as String?,
        obstetricDetails: json['obstetricDetails'] != null
            ? ObstetricDetailsRx.fromJson(json['obstetricDetails'] as Map<String, dynamic>)
            : null,
        jointExamination: json['jointExamination'] != null
            ? JointExaminationRx.fromJson(json['jointExamination'] as Map<String, dynamic>)
            : null,
        medicines: (json['medicines'] as List<dynamic>?)
                ?.map((m) => PrescribedMedicineRx.fromJson(m as Map<String, dynamic>))
                .toList() ??
            [],
        investigationsAdvised: (json['investigationsAdvised'] as List<dynamic>?)
                ?.map((e) => e as String)
                .toList() ??
            [],
        procedureAdvised: json['procedureAdvised'] as String?,
        procedureTentativeDate: _parseDate(json['procedureTentativeDate']),
        followUpDays: json['followUpDays'] as int?,
        followUpDate: json['followUpDate'] as String?,
        dietInstructions: json['dietInstructions'] as String?,
        status: PrescriptionStatus.values.firstWhere(
          (s) => s.name == json['status'],
          orElse: () => PrescriptionStatus.saved,
        ),
        sentAt: _parseDate(json['sentAt']),
        createdAt: _parseDate(json['createdAt']) ?? DateTime.now(),
        updatedAt: _parseDate(json['updatedAt']) ?? DateTime.now(),
      );
}
