import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../../core/services/firestore_collections.dart';
import '../models/patient_rx.dart';
import 'patients_repository.dart';

class FirestorePatientsRepository implements PatientsRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final PatientsRepository _sharedFallback = InMemoryPatientsRepository();

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection(FirestoreCollections.patients);

  static String normalizePhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 10) return '+91$digits';
    if (digits.length == 12 && digits.startsWith('91')) return '+$digits';
    return raw.trim();
  }

  @override
  Stream<List<PatientRx>> streamPatients() async* {
    try {
      yield* _collection
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map<List<PatientRx>>((snapshot) {
        return snapshot.docs
            .map((doc) => PatientRx.fromJson(doc.data()))
            .toList();
      }).handleError((error) {
        debugPrint('Firestore streamPatients error: $error');
      });
    } catch (e) {
      debugPrint('FirestorePatientsRepository stream error: $e');
      yield* _sharedFallback.streamPatients();
    }
  }

  @override
  Future<PatientRx?> findByPhone(String rawPhone) async {
    final norm = normalizePhone(rawPhone);
    try {
      final query = await _collection
          .where('phone', isEqualTo: norm)
          .limit(1)
          .get();
      if (query.docs.isNotEmpty) {
        return PatientRx.fromJson(query.docs.first.data());
      }
    } catch (e) {
      debugPrint('Firestore findByPhone error: $e');
    }
    return _sharedFallback.findByPhone(rawPhone);
  }

  @override
  Future<PatientRx?> getById(String id) async {
    try {
      final doc = await _collection.doc(id).get();
      if (doc.exists && doc.data() != null) {
        return PatientRx.fromJson(doc.data()!);
      }
    } catch (e) {
      debugPrint('Firestore getById error: $e');
    }
    return _sharedFallback.getById(id);
  }

  @override
  Future<PatientRx> upsert(PatientRx patient) async {
    await _sharedFallback.upsert(patient);
    try {
      await _collection
          .doc(patient.id)
          .set(patient.toJson(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('Firestore upsert patient error: $e');
    }
    return patient;
  }

  @override
  Future<void> markRegistrationFeeBilled(String patientId) async {
    await _sharedFallback.markRegistrationFeeBilled(patientId);
    try {
      await _collection.doc(patientId).update({'registrationFeeBilled': true});
    } catch (e) {
      debugPrint('Firestore markRegistrationFeeBilled error: $e');
    }
  }

  @override
  Future<void> clear() async {
    await _sharedFallback.clear();
  }
}
