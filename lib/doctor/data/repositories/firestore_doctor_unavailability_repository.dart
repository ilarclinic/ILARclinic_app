import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../../core/services/firestore_collections.dart';
import '../models/doctor_unavailability_rx.dart';
import 'doctor_unavailability_repository.dart';

class FirestoreDoctorUnavailabilityRepository
    implements DoctorUnavailabilityRepository {
  final CollectionReference<Map<String, dynamic>> _collection =
      FirebaseFirestore.instance
          .collection(FirestoreCollections.doctorUnavailability);

  static final LocalDoctorUnavailabilityRepository _localFallback =
      LocalDoctorUnavailabilityRepository();

  @override
  Stream<List<DoctorUnavailabilityRx>> watchUnavailability(
      String doctorId) {
    try {
      return _collection
          .where('doctorId', isEqualTo: doctorId)
          .snapshots()
          .map((snapshot) {
        return snapshot.docs.map((doc) {
          final data = doc.data();
          return DoctorUnavailabilityRx.fromJson(data);
        }).toList();
      }).handleError((e) {
        debugPrint('Firestore watchUnavailability stream notice: $e');
      });
    } catch (e) {
      debugPrint('Firestore watchUnavailability error: $e. Falling back to local.');
      return _localFallback.watchUnavailability(doctorId);
    }
  }

  @override
  Future<List<DoctorUnavailabilityRx>> getUnavailability(
      String doctorId) async {
    try {
      final snapshot =
          await _collection.where('doctorId', isEqualTo: doctorId).get();
      return snapshot.docs.map((doc) {
        return DoctorUnavailabilityRx.fromJson(doc.data());
      }).toList();
    } catch (e) {
      debugPrint('Firestore getUnavailability error: $e');
      return _localFallback.getUnavailability(doctorId);
    }
  }

  @override
  Future<void> markUnavailable({
    required String doctorId,
    required String doctorName,
    required List<String> dates,
    required String reason,
    required bool closeBooking,
    required bool cancelAppointments,
  }) async {
    final now = DateTime.now();

    // 1. Update local fallback first
    await _localFallback.markUnavailable(
      doctorId: doctorId,
      doctorName: doctorName,
      dates: dates,
      reason: reason,
      closeBooking: closeBooking,
      cancelAppointments: cancelAppointments,
    );

    // 2. Persist to Firestore
    try {
      final batch = FirebaseFirestore.instance.batch();
      for (final date in dates) {
        final docId = '${doctorId}_$date';
        final docRef = _collection.doc(docId);
        final item = DoctorUnavailabilityRx(
          id: docId,
          doctorId: doctorId,
          doctorName: doctorName,
          date: date,
          reason: reason,
          closeBooking: closeBooking,
          cancelAppointments: cancelAppointments,
          createdAt: now,
        );
        batch.set(docRef, item.toJson(), SetOptions(merge: true));
      }
      await batch.commit();
      debugPrint('Successfully marked unavailable dates in Firestore: $dates');
    } catch (e) {
      debugPrint('Firestore markUnavailable error: $e');
    }
  }

  @override
  Future<void> reopenDate(String doctorId, String date) async {
    await _localFallback.reopenDate(doctorId, date);
    try {
      final docId = '${doctorId}_$date';
      await _collection.doc(docId).delete();
      debugPrint('Reopened date in Firestore: $date for doctor $doctorId');
    } catch (e) {
      debugPrint('Firestore reopenDate error: $e');
    }
  }

  @override
  Future<bool> isDoctorUnavailable(String doctorId, String date) async {
    try {
      final docId = '${doctorId}_$date';
      final doc = await _collection.doc(docId).get();
      if (doc.exists) {
        final data = doc.data();
        return data?['closeBooking'] as bool? ?? true;
      }
    } catch (e) {
      debugPrint('Firestore isDoctorUnavailable error: $e');
    }
    return _localFallback.isDoctorUnavailable(doctorId, date);
  }
}
