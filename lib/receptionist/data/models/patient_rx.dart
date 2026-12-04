enum AgeUnit { years, months }
enum Gender { male, female, other }
enum PatientSource { reception, app }

class PatientRx {
  final String id;
  final String phone; // E.164 format, e.g. +919876543210
  final String name;
  final int ageValue;
  final AgeUnit ageUnit;
  final DateTime ageRecordedOn;
  final Gender gender;
  final String? guardianName;
  final String? guardianRelation;
  final PatientSource source;
  final bool isRegistered;
  final bool registrationFeeBilled;
  final DateTime? deskConsentAt;
  final DateTime createdAt;
  final String createdBy;
  final String? bloodGroup;
  final String? allergies;

  const PatientRx({
    required this.id,
    required this.phone,
    required this.name,
    required this.ageValue,
    required this.ageUnit,
    required this.ageRecordedOn,
    required this.gender,
    this.guardianName,
    this.guardianRelation,
    this.source = PatientSource.reception,
    this.isRegistered = true,
    this.registrationFeeBilled = false,
    this.deskConsentAt,
    required this.createdAt,
    required this.createdBy,
    this.bloodGroup,
    this.allergies,
  });

  /// Calculates forward age based on the recorded date
  int get calculatedAgeYears {
    if (ageUnit == AgeUnit.months) {
      final monthsPassed = (DateTime.now().year - ageRecordedOn.year) * 12 +
          (DateTime.now().month - ageRecordedOn.month);
      return (ageValue + monthsPassed) ~/ 12;
    }
    final yearsPassed = DateTime.now().year - ageRecordedOn.year;
    return ageValue + yearsPassed;
  }

  String get ageDisplayLabel {
    if (ageUnit == AgeUnit.months) {
      final monthsPassed = (DateTime.now().year - ageRecordedOn.year) * 12 +
          (DateTime.now().month - ageRecordedOn.month);
      final totalMonths = ageValue + monthsPassed;
      if (totalMonths < 24) {
        return '$totalMonths mos';
      }
      return '${totalMonths ~/ 12} yrs';
    }
    final currentAge = calculatedAgeYears;
    return '$currentAge yrs';
  }

  String get ageLabel => ageDisplayLabel;

  bool get isUnder18 => calculatedAgeYears < 18;

  PatientRx copyWith({
    String? id,
    String? phone,
    String? name,
    int? ageValue,
    AgeUnit? ageUnit,
    DateTime? ageRecordedOn,
    Gender? gender,
    String? guardianName,
    String? guardianRelation,
    PatientSource? source,
    bool? isRegistered,
    bool? registrationFeeBilled,
    DateTime? deskConsentAt,
    DateTime? createdAt,
    String? createdBy,
    String? bloodGroup,
    String? allergies,
  }) {
    return PatientRx(
      id: id ?? this.id,
      phone: phone ?? this.phone,
      name: name ?? this.name,
      ageValue: ageValue ?? this.ageValue,
      ageUnit: ageUnit ?? this.ageUnit,
      ageRecordedOn: ageRecordedOn ?? this.ageRecordedOn,
      gender: gender ?? this.gender,
      guardianName: guardianName ?? this.guardianName,
      guardianRelation: guardianRelation ?? this.guardianRelation,
      source: source ?? this.source,
      isRegistered: isRegistered ?? this.isRegistered,
      registrationFeeBilled: registrationFeeBilled ?? this.registrationFeeBilled,
      deskConsentAt: deskConsentAt ?? this.deskConsentAt,
      createdAt: createdAt ?? this.createdAt,
      createdBy: createdBy ?? this.createdBy,
      bloodGroup: bloodGroup ?? this.bloodGroup,
      allergies: allergies ?? this.allergies,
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
        'phone': phone,
        'name': name,
        'ageValue': ageValue,
        'ageUnit': ageUnit.name,
        'ageRecordedOn': ageRecordedOn.toIso8601String(),
        'gender': gender.name,
        'guardianName': guardianName,
        'guardianRelation': guardianRelation,
        'source': source.name,
        'isRegistered': isRegistered,
        'registrationFeeBilled': registrationFeeBilled,
        'deskConsentAt': deskConsentAt?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'createdBy': createdBy,
        'bloodGroup': bloodGroup,
        'allergies': allergies,
      };

  factory PatientRx.fromJson(Map<String, dynamic> json) => PatientRx(
        id: json['id'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        name: json['name'] as String? ?? '',
        ageValue: (json['ageValue'] as num?)?.toInt() ?? 0,
        ageUnit: AgeUnit.values.firstWhere(
          (u) => u.name == json['ageUnit'],
          orElse: () => AgeUnit.years,
        ),
        ageRecordedOn: _parseDate(json['ageRecordedOn']) ?? DateTime.now(),
        gender: Gender.values.firstWhere(
          (g) => g.name == json['gender'],
          orElse: () => Gender.male,
        ),
        guardianName: json['guardianName'] as String?,
        guardianRelation: json['guardianRelation'] as String?,
        source: PatientSource.values.firstWhere(
          (s) => s.name == json['source'],
          orElse: () => PatientSource.reception,
        ),
        isRegistered: json['isRegistered'] as bool? ?? true,
        registrationFeeBilled: json['registrationFeeBilled'] as bool? ?? false,
        deskConsentAt: _parseDate(json['deskConsentAt']),
        createdAt: _parseDate(json['createdAt']) ?? DateTime.now(),
        createdBy: json['createdBy'] as String? ?? 'reception',
        bloodGroup: json['bloodGroup'] as String?,
        allergies: json['allergies'] as String?,
      );
}
