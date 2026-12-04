import 'dart:async';
import 'dart:convert';
import '../catalogue/medicines_catalogue_data.dart';
import '../models/medicine_rx.dart';

abstract class MedicinesRepository {
  Stream<List<MedicineRx>> watchMedicines();
  Future<List<MedicineRx>> getMedicines();
  Future<void> addMedicine(MedicineRx medicine);
  Future<void> deleteMedicine(String medicineId);
  Future<void> updateStock(String medicineId, int newQuantity);
  Future<void> adjustStock(String medicineId, int delta);
  Future<List<MedicineRx>> searchMedicines(String query);
}

class LocalMedicinesRepository implements MedicinesRepository {
  final List<MedicineRx> _medicines = [];
  final _controller = StreamController<List<MedicineRx>>.broadcast();

  LocalMedicinesRepository() {
    _initMedicines();
    _emit();
  }

  void _initMedicines() {
    // Load Indian Outpatient Medicine Catalogue (stock starts at 0 for real inventory)
    try {
      final decoded = jsonDecode(kMedicinesCatalogueJson);
      if (decoded is List) {
        final existingIds = _medicines.map((m) => m.id).toSet();
        for (final item in decoded) {
          if (item is Map) {
            final map = Map<String, dynamic>.from(item);
            final med = MedicineRx.fromJson(map);
            if (!existingIds.contains(med.id)) {
              _medicines.add(med);
              existingIds.add(med.id);
            }
          }
        }
      }
    } catch (e) {
      // Retains defaultMedicines on fallback
    }
  }

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(List.unmodifiable(_medicines));
    }
  }

  @override
  Stream<List<MedicineRx>> watchMedicines() async* {
    yield List.unmodifiable(_medicines);
    yield* _controller.stream;
  }

  @override
  Future<List<MedicineRx>> getMedicines() async => List.unmodifiable(_medicines);

  @override
  Future<void> addMedicine(MedicineRx medicine) async {
    _medicines.insert(0, medicine);
    _emit();
  }

  @override
  Future<void> deleteMedicine(String medicineId) async {
    _medicines.removeWhere((m) => m.id == medicineId);
    _emit();
  }

  @override
  Future<void> updateStock(String medicineId, int newQuantity) async {
    final idx = _medicines.indexWhere((m) => m.id == medicineId);
    if (idx >= 0) {
      final safeQty = newQuantity < 0 ? 0 : newQuantity;
      _medicines[idx] = _medicines[idx].copyWith(quantityInStock: safeQty);
      _emit();
    }
  }

  @override
  Future<void> adjustStock(String medicineId, int delta) async {
    final idx = _medicines.indexWhere((m) => m.id == medicineId);
    if (idx >= 0) {
      final current = _medicines[idx].quantityInStock;
      final updated = (current + delta) < 0 ? 0 : (current + delta);
      _medicines[idx] = _medicines[idx].copyWith(quantityInStock: updated);
      _emit();
    }
  }

  @override
  Future<List<MedicineRx>> searchMedicines(String query) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return List.unmodifiable(_medicines);
    return _medicines.where((m) {
      return m.brandName.toLowerCase().contains(q) ||
          m.genericName.toLowerCase().contains(q);
    }).toList();
  }
}
