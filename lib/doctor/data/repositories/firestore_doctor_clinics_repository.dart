import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../../core/services/firestore_collections.dart';
import '../models/doctor_clinic_rx.dart';
import 'doctor_clinics_repository.dart';

class FirestoreDoctorClinicsRepository implements DoctorClinicsRepository {
  final CollectionReference<Map<String, dynamic>> _collection =
      FirebaseFirestore.instance.collection(FirestoreCollections.doctorClinics);

  @override
  Stream<List<DoctorClinicRx>> watchClinicsForDoctor(String doctorId) {
    return _collection
        .where('doctorId', isEqualTo: doctorId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => DoctorClinicRx.fromJson(doc.data()))
          .toList()
        ..sort((a, b) => a.clinicName.compareTo(b.clinicName));
      return list;
    });
  }

  @override
  Stream<List<DoctorClinicRx>> watchAllClinics() {
    return _collection.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => DoctorClinicRx.fromJson(doc.data()))
          .toList()
        ..sort((a, b) => a.clinicName.compareTo(b.clinicName));
      return list;
    });
  }

  @override
  Future<List<DoctorClinicRx>> getClinicsForDoctor(String doctorId) async {
    final snapshot =
        await _collection.where('doctorId', isEqualTo: doctorId).get();
    final list = snapshot.docs
        .map((doc) => DoctorClinicRx.fromJson(doc.data()))
        .toList()
      ..sort((a, b) => a.clinicName.compareTo(b.clinicName));
    return list;
  }

  @override
  Future<void> saveClinic(DoctorClinicRx clinic) async {
    try {
      await _collection
          .doc(clinic.id)
          .set(clinic.toJson(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('Firestore saveClinic error: $e');
      rethrow;
    }
  }

  @override
  Future<void> deleteClinic(String clinicId) async {
    try {
      await _collection.doc(clinicId).delete();
    } catch (e) {
      debugPrint('Firestore deleteClinic error: $e');
      rethrow;
    }
  }

  @override
  Future<void> toggleClinicActive(String clinicId, bool isActive) async {
    try {
      await _collection.doc(clinicId).update({
        'isActive': isActive,
        'updatedAt': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      debugPrint('Firestore toggleClinicActive error: $e');
      rethrow;
    }
  }
}
