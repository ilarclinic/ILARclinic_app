import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../core/services/firestore_collections.dart';
import '../models/bell_call_rx.dart';
import 'bell_calls_repository.dart';

class FirestoreBellCallsRepository implements BellCallsRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final BellCallsRepository _fallback = LocalBellCallsRepository();

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection(FirestoreCollections.bellCalls);

  @override
  Stream<BellCallRx?> watchActiveBellCall() async* {
    try {
      yield* _collection
          .where('status', isEqualTo: BellCallStatus.ringing.name)
          .orderBy('createdAt', descending: true)
          .limit(1)
          .snapshots()
          .map<BellCallRx?>((snapshot) {
            if (snapshot.docs.isNotEmpty) {
              return BellCallRx.fromJson(snapshot.docs.first.data());
            }
            return null;
          })
          .handleError((error) {
            debugPrint('Firestore watchActiveBellCall notice: $error');
          });
    } catch (e) {
      debugPrint('FirestoreBellCallsRepository error: $e');
      yield* _fallback.watchActiveBellCall();
    }
  }

  @override
  Future<void> ringBell(String doctorId, String doctorName) async {
    await _fallback.ringBell(doctorId, doctorName);
    try {
      final now = DateTime.now();
      final id = 'BELL-${now.millisecondsSinceEpoch}';
      await _collection.doc(id).set({
        'id': id,
        'doctorId': doctorId,
        'doctorName': doctorName,
        'createdAt': FieldValue.serverTimestamp(),
        'status': BellCallStatus.ringing.name,
      });
    } catch (e) {
      debugPrint('Firestore ringBell notice: $e');
    }
  }

  @override
  Future<void> stopBell([String? doctorId]) async {
    await _fallback.stopBell(doctorId);
    try {
      final query = await _collection
          .where('status', isEqualTo: BellCallStatus.ringing.name)
          .get();
      final batch = _firestore.batch();
      for (final doc in query.docs) {
        if (doctorId == null || doc.data()['doctorId'] == doctorId) {
          batch.update(doc.reference, {
            'status': BellCallStatus.stopped.name,
            'stoppedAt': FieldValue.serverTimestamp(),
          });
        }
      }
      await batch.commit();
    } catch (e) {
      debugPrint('Firestore stopBell notice: $e');
    }
  }

  @override
  Future<void> acknowledgeBell(String callId, String staffName) async {
    await _fallback.acknowledgeBell(callId, staffName);
    try {
      await _collection.doc(callId).update({
        'status': BellCallStatus.acknowledged.name,
        'acknowledgedAt': FieldValue.serverTimestamp(),
        'acknowledgedBy': staffName,
      });
    } catch (e) {
      debugPrint('Firestore acknowledgeBell error: $e');
    }
  }

  @override
  Future<void> acknowledgeCall(
    String callId, [
    String staffName = 'Reception',
  ]) => acknowledgeBell(callId, staffName);

  @override
  Future<void> clear() async {
    await _fallback.clear();
  }
}
