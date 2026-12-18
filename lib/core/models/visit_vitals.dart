/// Standard pedal edema presets shared between Receptionist check-in and Doctor Rx.
const List<String> kPedalEdemaPresets = [
  'Absent',
  'Grade 1+',
  'Grade 2+',
  'Grade 3+',
  'Bilateral Pitting',
  'Non-pitting',
];

/// Clinical vitals snapshot captured at reception triage or during consultation.
class VisitVitals {
  final String? spo2;
  final String? pulse;
  final String? bp;
  final String? temperature;
  final String? rr;
  final String? height;
  final String? weight;
  final String? pedalEdema;
  final String? recordedBy;
  final DateTime? recordedAt;

  const VisitVitals({
    this.spo2,
    this.pulse,
    this.bp,
    this.temperature,
    this.rr,
    this.height,
    this.weight,
    this.pedalEdema,
    this.recordedBy,
    this.recordedAt,
  });

  static String? _clean(String? v) {
    final trimmed = v?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  /// True if any vital field or non-default pedal edema value was entered.
  bool get hasAnyValue =>
      _clean(spo2) != null ||
      _clean(pulse) != null ||
      _clean(bp) != null ||
      _clean(temperature) != null ||
      _clean(rr) != null ||
      _clean(height) != null ||
      _clean(weight) != null ||
      (_clean(pedalEdema) != null && _clean(pedalEdema) != 'Absent');

  VisitVitals copyWith({
    String? spo2,
    String? pulse,
    String? bp,
    String? temperature,
    String? rr,
    String? height,
    String? weight,
    String? pedalEdema,
    String? recordedBy,
    DateTime? recordedAt,
  }) {
    return VisitVitals(
      spo2: spo2 ?? this.spo2,
      pulse: pulse ?? this.pulse,
      bp: bp ?? this.bp,
      temperature: temperature ?? this.temperature,
      rr: rr ?? this.rr,
      height: height ?? this.height,
      weight: weight ?? this.weight,
      pedalEdema: pedalEdema ?? this.pedalEdema,
      recordedBy: recordedBy ?? this.recordedBy,
      recordedAt: recordedAt ?? this.recordedAt,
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
        if (_clean(spo2) != null) 'spo2': _clean(spo2),
        if (_clean(pulse) != null) 'pulse': _clean(pulse),
        if (_clean(bp) != null) 'bp': _clean(bp),
        if (_clean(temperature) != null) 'temperature': _clean(temperature),
        if (_clean(rr) != null) 'rr': _clean(rr),
        if (_clean(height) != null) 'height': _clean(height),
        if (_clean(weight) != null) 'weight': _clean(weight),
        if (_clean(pedalEdema) != null) 'pedalEdema': _clean(pedalEdema),
        if (_clean(recordedBy) != null) 'recordedBy': _clean(recordedBy),
        if (recordedAt != null) 'recordedAt': recordedAt!.toIso8601String(),
      };

  factory VisitVitals.fromJson(Map<String, dynamic> json) {
    return VisitVitals(
      spo2: _clean(json['spo2'] as String?),
      pulse: _clean(json['pulse'] as String?),
      bp: _clean(json['bp'] as String?),
      temperature: _clean(json['temperature'] as String?),
      rr: _clean(json['rr'] as String?),
      height: _clean(json['height'] as String?),
      weight: _clean(json['weight'] as String?),
      pedalEdema: _clean(json['pedalEdema'] as String?),
      recordedBy: _clean(json['recordedBy'] as String?),
      recordedAt: _parseDate(json['recordedAt']),
    );
  }
}
