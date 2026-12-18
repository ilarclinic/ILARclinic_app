import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../../core/models/visit_vitals.dart';
import '../../../core/services/firestore_collections.dart';
import '../models/visit_rx.dart';
import 'visits_repository.dart';

class FirestoreVisitsRepository implements VisitsRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final VisitsRepository _sharedFallback = InMemoryVisitsRepository();

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection(FirestoreCollections.visits);

  @override
  Stream<List<VisitRx>> streamAll() async* {
    try {
      yield* _collection
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map<List<VisitRx>>((snapshot) {
        return snapshot.docs
            .map((doc) => VisitRx.fromJson(doc.data()))
            .toList();
      }).handleError((error) {
        debugPrint('Firestore streamAll visits error: $error');
      });
    } catch (e) {
      debugPrint('FirestoreVisitsRepository streamAll error: $e');
      yield* _sharedFallback.streamAll();
    }
  }

  @override
  Stream<List<VisitRx>> streamForDate(String dateYMD) async* {
    try {
      yield* _collection
          .where('date', isEqualTo: dateYMD)
          .orderBy('tokenNo')
          .snapshots()
          .map<List<VisitRx>>((snapshot) {
        return snapshot.docs
            .map((doc) => VisitRx.fromJson(doc.data()))
            .toList();
      }).handleError((error) {
        debugPrint('Firestore streamForDate error: $error');
      });
    } catch (e) {
      debugPrint('FirestoreVisitsRepository streamForDate error: $e');
      yield* _sharedFallback.streamForDate(dateYMD);
    }
  }

  @override
  Future<VisitRx> createWalkIn({
    required String patientId,
    required String patientName,
    required String phone,
    required String ageLabel,
    required String gender,
    required String doctorId,
    required String doctorName,
    required String dateYMD,
    String? reason,
    VisitVitals? vitals,
    required String createdBy,
  }) async {
    // 1. Update in-memory fallback
    final visit = await _sharedFallback.createWalkIn(
      patientId: patientId,
      patientName: patientName,
      phone: phone,
      ageLabel: ageLabel,
      gender: gender,
      doctorId: doctorId,
      doctorName: doctorName,
      dateYMD: dateYMD,
      reason: reason,
      vitals: vitals,
      createdBy: createdBy,
    );

    // 2. Persist to Firestore
    try {
      await _collection
          .doc(visit.id)
          .set(visit.toJson(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('Firestore createWalkIn error: $e');
    }

    return visit;
  }

  @override
  Future<VisitRx> upsertVisit(VisitRx visit) async {
    await _sharedFallback.upsertVisit(visit);
    try {
      await _collection
          .doc(visit.id)
          .set(visit.toJson(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('Firestore upsertVisit error: $e');
    }
    return visit;
  }

  @override
  Future<void> checkIn(String visitId, {VisitVitals? vitals}) async {
    await _sharedFallback.checkIn(visitId, vitals: vitals);
    try {
      await _collection.doc(visitId).update({
        'checkInAt': FieldValue.serverTimestamp(),
        'status': VisitStatus.waiting.name,
        if (vitals != null && vitals.hasAnyValue) 'vitals': vitals.toJson(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Firestore checkIn error: $e');
    }
  }

  @override
  Future<void> setUrgent(String visitId, bool isUrgent) async {
    await _sharedFallback.setUrgent(visitId, isUrgent);
    try {
      await _collection.doc(visitId).update({
        'isUrgent': isUrgent,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Firestore setUrgent error: $e');
    }
  }

  @override
  Future<void> markNoShow(String visitId) async {
    await _sharedFallback.markNoShow(visitId);
    try {
      await _collection.doc(visitId).update({
        'status': VisitStatus.noShow.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Firestore markNoShow error: $e');
    }
  }

  @override
  Future<void> cancel(String visitId, String reason) async {
    await _sharedFallback.cancel(visitId, reason);
    try {
      await _collection.doc(visitId).update({
        'status': VisitStatus.cancelled.name,
        'cancelReason': reason,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Firestore cancel error: $e');
    }
  }

  @override
  Future<void> setStatus(String visitId, VisitStatus status) async {
    await _sharedFallback.setStatus(visitId, status);
    try {
      await _collection.doc(visitId).update({
        'status': status.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Firestore setStatus error: $e');
    }
  }

  @override
  Future<void> startConsultation(String visitId) async {
    await setStatus(visitId, VisitStatus.inConsultation);
  }

  String _linkedAppointmentId(String visitId) =>
      visitId.startsWith('visit_') ? visitId.substring(6) : visitId;

  Future<void> _syncLinkedAppointmentStatus(
    String visitId,
    String statusName, {
    bool? hasPrescription,
  }) async {
    final aptId = _linkedAppointmentId(visitId);
    if (aptId.isEmpty) return;
    try {
      final aptRef = _firestore
          .collection(FirestoreCollections.appointments)
          .doc(aptId);
      final snap = await aptRef.get();
      if (snap.exists) {
        await aptRef.update({
          'status': statusName,
          'hasPrescription': ?hasPrescription,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      debugPrint('Sync linked appointment status ($statusName) notice: $e');
    }
  }

  @override
  Future<void> complete(String visitId, {bool hasPrescription = false}) async {
    await setStatus(visitId, VisitStatus.completed);
    await _syncLinkedAppointmentStatus(
      visitId,
      'completed',
      hasPrescription: hasPrescription ? true : null,
    );
  }

  @override
  Future<void> undoComplete(String visitId) async {
    await setStatus(visitId, VisitStatus.waiting);
    await _syncLinkedAppointmentStatus(visitId, 'confirmed');
  }

  @override
  Future<VisitRx> createVisit(VisitRx visit) => upsertVisit(visit);

  @override
  Future<List<VisitRx>> getTodayQueueForPatient(String patientId, String dateYMD) async {
    try {
      final query = await _collection
          .where('patientId', isEqualTo: patientId)
          .where('date', isEqualTo: dateYMD)
          .get();
      if (query.docs.isNotEmpty) {
        return query.docs.map((d) => VisitRx.fromJson(d.data())).toList();
      }
    } catch (e) {
      debugPrint('Firestore getTodayQueueForPatient error: $e');
    }
    return _sharedFallback.getTodayQueueForPatient(patientId, dateYMD);
  }

  @override
  Future<void> clear() async {
    await _sharedFallback.clear();
  }
}
