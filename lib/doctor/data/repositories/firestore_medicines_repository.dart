import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../../core/services/firestore_collections.dart';
import '../models/medicine_rx.dart';
import 'medicines_repository.dart';

class FirestoreMedicinesRepository implements MedicinesRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final MedicinesRepository _sharedFallback = LocalMedicinesRepository();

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
    await _sharedFallback.updateStock(medicineId, newQuantity);
    try {
      await _collection.doc(medicineId).update({
        'quantityInStock': newQuantity < 0 ? 0 : newQuantity,
      });
    } catch (e) {
      debugPrint('Firestore updateStock error: $e');
    }
  }

  @override
  Future<void> adjustStock(String medicineId, int delta) async {
    await _sharedFallback.adjustStock(medicineId, delta);
    try {
      await _collection.doc(medicineId).update({
        'quantityInStock': FieldValue.increment(delta),
      });
    } catch (e) {
      debugPrint('Firestore adjustStock error: $e');
    }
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

