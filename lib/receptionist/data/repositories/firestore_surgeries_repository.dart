import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../../../core/services/firestore_collections.dart';
import '../models/surgery_rx.dart';
import 'surgeries_repository.dart';

class FirestoreSurgeriesRepository implements SurgeriesRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final SurgeriesRepository _fallback = InMemorySurgeriesRepository();

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection(FirestoreCollections.surgeries);

  @override
  Stream<List<SurgeryRx>> streamAll() async* {
    if (FirebaseAuth.instance.currentUser == null) {
      yield* _fallback.streamAll();
      return;
    }
    try {
      yield* _collection
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map<List<SurgeryRx>>((snapshot) {
        return snapshot.docs
            .map((doc) => SurgeryRx.fromJson(doc.data()))
            .toList();
      }).handleError((error) {
        debugPrint('Firestore streamAll surgeries error: $error');
      });
    } catch (e) {
      debugPrint('FirestoreSurgeriesRepository streamAll error: $e');
      yield* _fallback.streamAll();
    }
  }

  @override
  Future<SurgeryRx> createSurgery(SurgeryRx surgery) async {
    await _fallback.createSurgery(surgery);
    try {
      await _collection
          .doc(surgery.id)
          .set(surgery.toJson(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('Firestore createSurgery error: $e');
    }
    return surgery;
  }

  @override
  Future<SurgeryRx> upsertFromDoctor({
    required String patientId,
    required String patientName,
    required String phone,
    required String doctorId,
    required String doctorName,
    String? visitId,
    required String procedureName,
    required String procedureType,
    DateTime? surgeryDate,
    required bool askReceptionistForDate,
    required String location,
    String? notes,
  }) async {
    final surgery = await _fallback.upsertFromDoctor(
      patientId: patientId,
      patientName: patientName,
      phone: phone,
      doctorId: doctorId,
      doctorName: doctorName,
      visitId: visitId,
      procedureName: procedureName,
      procedureType: procedureType,
      surgeryDate: surgeryDate,
      askReceptionistForDate: askReceptionistForDate,
      location: location,
      notes: notes,
    );

    try {
      await _collection
          .doc(surgery.id)
          .set(surgery.toJson(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('Firestore upsertFromDoctor surgery error: $e');
    }

    return surgery;
  }

  @override
  Future<void> setDate({
    required String surgeryId,
    required DateTime date,
    required String changedBy,
  }) async {
    await _fallback.setDate(
      surgeryId: surgeryId,
      date: date,
      changedBy: changedBy,
    );
    try {
      final entry = SurgeryDateHistoryEntry(
        date: date,
        changedBy: changedBy,
        changedAt: DateTime.now(),
      );
      await _collection.doc(surgeryId).update({
        'surgeryDate': date.toIso8601String(),
        'dateStatus': SurgeryDateStatus.scheduled.name,
        'dateHistory': FieldValue.arrayUnion([entry.toJson()]),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Firestore setDate surgery error: $e');
    }
  }

  @override
  Future<void> markCompleted(String surgeryId) async {
    await _fallback.markCompleted(surgeryId);
    try {
      await _collection.doc(surgeryId).update({
        'status': SurgeryStatus.completed.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Firestore markCompleted surgery error: $e');
    }
  }

  @override
  Future<void> cancel(String surgeryId, String reason) async {
    await _fallback.cancel(surgeryId, reason);
    try {
      await _collection.doc(surgeryId).update({
        'status': SurgeryStatus.cancelled.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Firestore cancel surgery error: $e');
    }
  }

  @override
  Future<void> clear() async {
    await _fallback.clear();
  }
}

