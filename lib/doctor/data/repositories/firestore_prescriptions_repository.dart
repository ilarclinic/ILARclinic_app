import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../../core/services/firestore_collections.dart';
import '../models/prescription_rx.dart';
import 'prescriptions_repository.dart';

class FirestorePrescriptionsRepository implements PrescriptionsRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final PrescriptionsRepository _fallback = LocalPrescriptionsRepository();

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection(FirestoreCollections.prescriptions);

  @override
  Stream<List<PrescriptionRx>> watchPrescriptions() async* {
    try {
      yield* _collection.snapshots().map<List<PrescriptionRx>>((snapshot) {
        final list = snapshot.docs
            .map((doc) => PrescriptionRx.fromJson(doc.data()))
            .toList();
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      }).handleError((error) {
        debugPrint('Firestore watchPrescriptions error: $error');
      });
    } catch (e) {
      debugPrint('FirestorePrescriptionsRepository error: $e');
      yield* _fallback.watchPrescriptions();
    }
  }

  @override
  Future<List<PrescriptionRx>> getPrescriptions() async {
    try {
      final snapshot = await _collection.get();
      final list = snapshot.docs
          .map((doc) => PrescriptionRx.fromJson(doc.data()))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    } catch (e) {
      debugPrint('Firestore getPrescriptions error: $e');
      return await _fallback.getPrescriptions();
    }
  }

  @override
  Future<void> savePrescription(PrescriptionRx prescription) async {
    // 1. Update in-memory fallback immediately for instantaneous UI updates
    await _fallback.savePrescription(prescription);

    // 2. Persist to Firestore
    try {
      await _collection
          .doc(prescription.id)
          .set(prescription.toJson(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('Firestore savePrescription error: $e');
    }
  }

  @override
  Future<void> sendToPatient(String prescriptionId) async {
    await _fallback.sendToPatient(prescriptionId);
    try {
      await _collection.doc(prescriptionId).update({
        'status': PrescriptionStatus.sent.name,
        'sentAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Firestore sendToPatient error: $e');
    }
  }

  @override
  Future<void> unsendPrescription(String prescriptionId) async {
    await _fallback.unsendPrescription(prescriptionId);
    try {
      await _collection.doc(prescriptionId).update({
        'status': PrescriptionStatus.draft.name,
        'sentAt': null,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Firestore unsendPrescription error: $e');
    }
  }

  @override
  Future<PrescriptionRx?> getPrescriptionByVisit(String visitId) async {
    try {
      final query = await _collection
          .where('visitId', isEqualTo: visitId)
          .limit(1)
          .get();
      if (query.docs.isNotEmpty) {
        return PrescriptionRx.fromJson(query.docs.first.data());
      }
    } catch (e) {
      debugPrint('Firestore getPrescriptionByVisit error: $e');
    }
    return _fallback.getPrescriptionByVisit(visitId);
  }

  @override
  Future<List<PrescriptionRx>> getPrescriptionsByPatient(String patientId) async {
    try {
      final query = await _collection
          .where('patientId', isEqualTo: patientId)
          .orderBy('createdAt', descending: true)
          .get();
      if (query.docs.isNotEmpty) {
        return query.docs
            .map((doc) => PrescriptionRx.fromJson(doc.data()))
            .toList();
      }
    } catch (e) {
      debugPrint('Firestore getPrescriptionsByPatient error: $e');
    }
    return _fallback.getPrescriptionsByPatient(patientId);
  }
}
