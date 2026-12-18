import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../../core/services/firestore_collections.dart';
import '../models/bill_rx.dart';
import 'bills_repository.dart';

class FirestoreBillsRepository implements BillsRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final BillsRepository _fallback = InMemoryBillsRepository();

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection(FirestoreCollections.bills);

  @override
  Stream<List<BillRx>> streamAll() async* {
    try {
      yield* _collection
          .snapshots()
          .map<List<BillRx>>((snapshot) {
        final list = <BillRx>[];
        for (final doc in snapshot.docs) {
          try {
            final data = Map<String, dynamic>.from(doc.data());
            list.add(BillRx.fromJson(data));
          } catch (e) {
            debugPrint('Failed to parse bill doc ${doc.id}: $e');
          }
        }
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      }).handleError((error) {
        debugPrint('Firestore streamAll bills error: $error');
      });
    } catch (e) {
      debugPrint('FirestoreBillsRepository streamAll error: $e');
      yield* _fallback.streamAll();
    }
  }

  @override
  Stream<List<BillRx>> streamForDate(String dateYMD) async* {
    try {
      yield* _collection
          .where('date', isEqualTo: dateYMD)
          .snapshots()
          .map<List<BillRx>>((snapshot) {
        final list = <BillRx>[];
        for (final doc in snapshot.docs) {
          try {
            final data = Map<String, dynamic>.from(doc.data());
            list.add(BillRx.fromJson(data));
          } catch (e) {
            debugPrint('Failed to parse bill doc for date ${doc.id}: $e');
          }
        }
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      }).handleError((error) {
        debugPrint('Firestore streamForDate bills error: $error');
      });
    } catch (e) {
      debugPrint('FirestoreBillsRepository streamForDate error: $e');
      yield* _fallback.streamForDate(dateYMD);
    }
  }

  @override
  Future<String> generateNextBillId(String dateYMD) async {
    try {
      final cleanDate = dateYMD.replaceAll('-', '');
      final prefix = 'BILL-$cleanDate-';
      final snap = await _collection.where('date', isEqualTo: dateYMD).get();
      int maxSeq = 0;
      for (final doc in snap.docs) {
        final id = doc.id;
        if (id.startsWith(prefix)) {
          final seqStr = id.substring(prefix.length);
          final seq = int.tryParse(seqStr) ?? 0;
          if (seq > maxSeq) maxSeq = seq;
        }
      }
      final nextSeq = (maxSeq + 1).toString().padLeft(3, '0');
      return '$prefix$nextSeq';
    } catch (e) {
      debugPrint('Firestore generateNextBillId error: $e');
      final fallbackId = await _fallback.generateNextBillId(dateYMD);
      return fallbackId;
    }
  }

  @override
  Future<BillRx> createBill(BillRx bill) async {
    await _fallback.createBill(bill);
    try {
      await _collection
          .doc(bill.id)
          .set(bill.toJson(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('Firestore createBill error: $e');
    }
    return bill;
  }

  @override
  Future<void> updateItems(String billId, List<BillLineItem> items) async {
    await _fallback.updateItems(billId, items);
    try {
      double newTotal = 0;
      for (final item in items) {
        newTotal += item.amount;
      }
      await _collection.doc(billId).update({
        'items': items.map((i) => i.toJson()).toList(),
        'totalAmount': double.parse(newTotal.toStringAsFixed(2)),
      });
    } catch (e) {
      debugPrint('Firestore updateItems error: $e');
    }
  }

  @override
  Future<void> markAsPaid(String billId, PaymentMethod method) async {
    await _fallback.markAsPaid(billId, method);
    try {
      await _collection.doc(billId).update({
        'paymentStatus': PaymentStatus.paid.name,
        'paymentMethod': method.name,
        'paidAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Firestore markAsPaid error: $e');
    }
  }

  @override
  Future<void> markSeen(String billId) async {
    await _fallback.markSeen(billId);
    try {
      await _collection.doc(billId).update({'isSeenByReceptionist': true});
    } catch (e) {
      debugPrint('Firestore markSeen error: $e');
    }
  }

  @override
  Future<BillRx?> getById(String billId) async {
    try {
      final doc = await _collection.doc(billId).get();
      if (doc.exists && doc.data() != null) {
        return BillRx.fromJson(doc.data()!);
      }
    } catch (e) {
      debugPrint('Firestore getById bill error: $e');
    }
    return _fallback.getById(billId);
  }

  @override
  Future<void> deleteBill(String billId) async {
    await _fallback.deleteBill(billId);
    try {
      await _collection.doc(billId).delete();
    } catch (e) {
      debugPrint('Firestore deleteBill error: $e');
    }
  }

  @override
  Future<void> updateReviewStatus(
    String billId, {
    required String reviewStatus,
    String? rejectionReason,
    bool? storedInPatient,
  }) async {
    await _fallback.updateReviewStatus(
      billId,
      reviewStatus: reviewStatus,
      rejectionReason: rejectionReason,
      storedInPatient: storedInPatient,
    );
    try {
      final data = <String, dynamic>{
        'reviewStatus': reviewStatus,
      };
      if (rejectionReason != null) {
        data['rejectionReason'] = rejectionReason;
      }
      if (storedInPatient != null) {
        data['storedInPatient'] = storedInPatient;
      }
      await _collection.doc(billId).update(data);
    } catch (e) {
      debugPrint('Firestore updateReviewStatus error: $e');
    }
  }

  @override
  Future<void> setSentToPatient(String billId, bool sent) async {
    await _fallback.setSentToPatient(billId, sent);
    try {
      await _collection.doc(billId).update({
        'sentToPatient': sent,
        if (sent) 'storedInPatient': true,
      });
    } catch (e) {
      debugPrint('Firestore setSentToPatient error: $e');
    }
  }

  @override
  Future<void> clear() async {
    await _fallback.clear();
  }
}
