class MedicineRx {
  final String id;
  final String brandName;
  final String genericName;
  final String form; // 'Tablet', 'Capsule', 'Syrup', 'Injection', 'Ointment', 'Drops'
  final String strength;
  final String specialty; // 'ortho', 'gynae', 'general'
  final String defaultDosage;
  final String defaultFrequency;
  final String defaultDuration;
  final String defaultFoodRelation;
  final String? instructions;
  final bool isAvailable;
  
  // Inventory tracking & Pricing
  final int? _quantityInStock;
  int get quantityInStock => _quantityInStock ?? 120;

  final int? _lowStockThreshold;
  int get lowStockThreshold => _lowStockThreshold ?? 20;

  final DateTime? expiryDate;

  final double? _pricePerUnit;
  double get pricePerUnit => _pricePerUnit ?? 12.0;

  final double? stripPrice;

  final int? _tabletsPerStrip;
  int get tabletsPerStrip => _tabletsPerStrip ?? 10;

  final DateTime? addedOn;

  const MedicineRx({
    required this.id,
    required this.brandName,
    required this.genericName,
    required this.form,
    required this.strength,
    required this.specialty,
    this.defaultDosage = '1 tablet',
    this.defaultFrequency = '1-0-1',
    this.defaultDuration = '5 days',
    this.defaultFoodRelation = 'After food',
    this.instructions,
    this.isAvailable = true,
    int? quantityInStock,
    int? lowStockThreshold,
    this.expiryDate,
    double? pricePerUnit,
    this.stripPrice,
    int? tabletsPerStrip,
    this.addedOn,
  })  : _quantityInStock = quantityInStock ?? 120,
        _lowStockThreshold = lowStockThreshold ?? 20,
        _pricePerUnit = pricePerUnit ?? 12.0,
        _tabletsPerStrip = tabletsPerStrip ?? 10;

  bool get isLowStock => quantityInStock <= lowStockThreshold && quantityInStock > 0;
  bool get isOutOfStock => quantityInStock <= 0;
  bool get isExpired => expiryDate != null && expiryDate!.isBefore(DateTime.now());
  bool get isExpiringSoon =>
      expiryDate != null &&
      !isExpired &&
      expiryDate!.isBefore(DateTime.now().add(const Duration(days: 60)));
  double get inventoryValue => quantityInStock * pricePerUnit;

  MedicineRx copyWith({
    String? id,
    String? brandName,
    String? genericName,
    String? form,
    String? strength,
    String? specialty,
    String? defaultDosage,
    String? defaultFrequency,
    String? defaultDuration,
    String? defaultFoodRelation,
    String? instructions,
    bool? isAvailable,
    int? quantityInStock,
    int? lowStockThreshold,
    DateTime? expiryDate,
    double? pricePerUnit,
    double? stripPrice,
    int? tabletsPerStrip,
    DateTime? addedOn,
  }) {
    return MedicineRx(
      id: id ?? this.id,
      brandName: brandName ?? this.brandName,
      genericName: genericName ?? this.genericName,
      form: form ?? this.form,
      strength: strength ?? this.strength,
      specialty: specialty ?? this.specialty,
      defaultDosage: defaultDosage ?? this.defaultDosage,
      defaultFrequency: defaultFrequency ?? this.defaultFrequency,
      defaultDuration: defaultDuration ?? this.defaultDuration,
      defaultFoodRelation: defaultFoodRelation ?? this.defaultFoodRelation,
      instructions: instructions ?? this.instructions,
      isAvailable: isAvailable ?? this.isAvailable,
      quantityInStock: quantityInStock ?? this.quantityInStock,
      lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
      expiryDate: expiryDate ?? this.expiryDate,
      pricePerUnit: pricePerUnit ?? this.pricePerUnit,
      stripPrice: stripPrice ?? this.stripPrice,
      tabletsPerStrip: tabletsPerStrip ?? this.tabletsPerStrip,
      addedOn: addedOn ?? this.addedOn,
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

  factory MedicineRx.fromJson(Map<String, dynamic> json) {
    return MedicineRx(
      id: json['id'] as String? ?? '',
      brandName: json['brandName'] as String? ?? '',
      genericName: json['genericName'] as String? ?? '',
      form: json['form'] as String? ?? 'Tablet',
      strength: json['strength'] as String? ?? '',
      specialty: json['specialty'] as String? ?? 'general',
      defaultDosage: json['defaultDosage'] as String? ?? '1 tablet',
      defaultFrequency: json['defaultFrequency'] as String? ?? '1-0-1',
      defaultDuration: json['defaultDuration'] as String? ?? '5 days',
      defaultFoodRelation: json['defaultFoodRelation'] as String? ?? 'After food',
      instructions: json['instructions'] as String?,
      isAvailable: json['isAvailable'] as bool? ?? true,
      quantityInStock: (json['quantityInStock'] as num?)?.toInt(),
      lowStockThreshold: (json['lowStockThreshold'] as num?)?.toInt(),
      expiryDate: _parseDate(json['expiryDate']),
      pricePerUnit: (json['pricePerUnit'] as num?)?.toDouble(),
      stripPrice: (json['stripPrice'] as num?)?.toDouble(),
      tabletsPerStrip: (json['tabletsPerStrip'] as num?)?.toInt(),
      addedOn: _parseDate(json['addedOn']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'brandName': brandName,
      'genericName': genericName,
      'form': form,
      'strength': strength,
      'specialty': specialty,
      'defaultDosage': defaultDosage,
      'defaultFrequency': defaultFrequency,
      'defaultDuration': defaultDuration,
      'defaultFoodRelation': defaultFoodRelation,
      'instructions': instructions,
      'isAvailable': isAvailable,
      'quantityInStock': quantityInStock,
      'lowStockThreshold': lowStockThreshold,
      'expiryDate': expiryDate?.toIso8601String(),
      'pricePerUnit': pricePerUnit,
      'stripPrice': stripPrice,
      'tabletsPerStrip': tabletsPerStrip,
      'addedOn': addedOn?.toIso8601String(),
    };
  }

  static const List<MedicineRx> defaultMedicines = [];
}
