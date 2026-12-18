import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../../core/services/brevo_email_service.dart';
import '../../../core/services/clinic_notification_service.dart';
import '../../../core/services/firestore_collections.dart';
import '../models/medicine_rx.dart';
import 'medicines_repository.dart';

class FirestoreMedicinesRepository implements MedicinesRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final MedicinesRepository _sharedFallback = LocalMedicinesRepository();
  static final Set<String> _sentStockAlertsToday = {};

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection(FirestoreCollections.medicines);

  @override
  Stream<List<MedicineRx>> watchMedicines() {
    try {
      return _collection
          .orderBy('brandName')
          .snapshots()
          .map<List<MedicineRx>>((snapshot) {
        return snapshot.docs
            .map((doc) => MedicineRx.fromJson(doc.data()))
            .toList();
      }).handleError((error) {
        debugPrint('Firestore watchMedicines error: $error');
      });
    } catch (e) {
      debugPrint('FirestoreMedicinesRepository error: $e');
      return _sharedFallback.watchMedicines();
    }
  }

  @override
  Future<List<MedicineRx>> getMedicines() async {
    try {
      final snapshot = await _collection.orderBy('brandName').get();
      return snapshot.docs
          .map((doc) => MedicineRx.fromJson(doc.data()))
          .toList();
    } catch (e) {
      debugPrint('Firestore getMedicines error: $e');
      return await _sharedFallback.getMedicines();
    }
  }

  @override
  Future<void> addMedicine(MedicineRx medicine) async {
    await _sharedFallback.addMedicine(medicine);
    try {
      await _collection
          .doc(medicine.id)
          .set(medicine.toJson(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('Firestore addMedicine error: $e');
    }
    await checkAndNotifyStock(medicine, medicine.quantityInStock);
  }

  @override
  Future<void> deleteMedicine(String medicineId) async {
    await _sharedFallback.deleteMedicine(medicineId);
    try {
      await _collection.doc(medicineId).delete();
    } catch (e) {
      debugPrint('Firestore deleteMedicine error: $e');
    }
  }

  @override
  Future<void> updateStock(String medicineId, int newQuantity) async {
    final safeQty = newQuantity < 0 ? 0 : newQuantity;
    await _sharedFallback.updateStock(medicineId, safeQty);
    MedicineRx? med;
    try {
      await _collection.doc(medicineId).update({
        'quantityInStock': safeQty,
      });
      final doc = await _collection.doc(medicineId).get();
      if (doc.exists && doc.data() != null) {
        med = MedicineRx.fromJson(doc.data()!);
      }
    } catch (e) {
      debugPrint('Firestore updateStock error: $e');
    }
    med ??= await _findLocalMedicine(medicineId);
    if (med != null) {
      await checkAndNotifyStock(med, safeQty);
    }
  }

  @override
  Future<void> adjustStock(String medicineId, int delta) async {
    await _sharedFallback.adjustStock(medicineId, delta);
    MedicineRx? med;
    try {
      await _collection.doc(medicineId).update({
        'quantityInStock': FieldValue.increment(delta),
      });
      final doc = await _collection.doc(medicineId).get();
      if (doc.exists && doc.data() != null) {
        med = MedicineRx.fromJson(doc.data()!);
      }
    } catch (e) {
      debugPrint('Firestore adjustStock error: $e');
    }
    med ??= await _findLocalMedicine(medicineId);
    if (med != null) {
      await checkAndNotifyStock(med, med.quantityInStock);
    }
  }

  Future<MedicineRx?> _findLocalMedicine(String medicineId) async {
    final all = await _sharedFallback.getMedicines();
    for (final m in all) {
      if (m.id == medicineId) return m;
    }
    return null;
  }

  /// Checks if [currentStock] has reached low-stock or out-of-stock and dispatches
  /// deduplicated daily in-app alerts + email to `ilarclinic@gmail.com`.
  @visibleForTesting
  static Future<void> checkAndNotifyStock(
    MedicineRx med,
    int currentStock,
  ) async {
    if (currentStock > med.lowStockThreshold) return;

    final now = DateTime.now();
    final dayKey =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final level = currentStock <= 0 ? 'oos' : 'low';
    final dedupKey = '${med.id}_${level}_$dayKey';
    if (!_sentStockAlertsToday.add(dedupKey)) return;

    try {
      await ClinicNotificationService.onPharmacyStockAlert(
        medicineId: med.id,
        medicineName: med.brandName,
        currentStock: currentStock,
        lowStockThreshold: med.lowStockThreshold,
      );
    } catch (e) {
      debugPrint('Pharmacy in-app stock alert error: $e');
    }

    try {
      await BrevoEmailService.sendPharmacyStockAlert(
        medicineName: med.brandName,
        genericName: med.genericName,
        strength: med.strength,
        form: med.form,
        currentStock: currentStock,
        lowStockThreshold: med.lowStockThreshold,
      );
    } catch (e) {
      debugPrint('Pharmacy email stock alert error: $e');
    }
  }

  @visibleForTesting
  static void resetStockAlertDedupForTest() {
    _sentStockAlertsToday.clear();
  }

  @override
  Future<List<MedicineRx>> searchMedicines(String query) async {
    final q = query.trim().toLowerCase();
    final all = await getMedicines();
    if (q.isEmpty) return all;
    return all.where((m) {
      return m.brandName.toLowerCase().contains(q) ||
          m.genericName.toLowerCase().contains(q);
    }).toList();
  }
}

