import 'dart:async';
import '../models/bill_rx.dart';

abstract class BillsRepository {
  Stream<List<BillRx>> streamAll();
  Stream<List<BillRx>> streamForDate(String dateYMD);
  Future<String> generateNextBillId(String dateYMD);
  Future<BillRx> createBill(BillRx bill);
  Future<void> updateItems(String billId, List<BillLineItem> items);
  Future<void> markAsPaid(String billId, PaymentMethod method);
  Future<void> markSeen(String billId);
  Future<BillRx?> getById(String billId);
  Future<void> deleteBill(String billId);
  Future<void> updateReviewStatus(
    String billId, {
    required String reviewStatus,
    String? rejectionReason,
    bool? storedInPatient,
  });
  Future<void> setSentToPatient(String billId, bool sent);
  Future<void> clear();
}

// TODO: remove when backend connects
class InMemoryBillsRepository implements BillsRepository {
  final List<BillRx> _bills = [];
  final _controller = StreamController<List<BillRx>>.broadcast();
  bool _idLock = false;

  InMemoryBillsRepository() {
    _emit();
  }

  void _emit() {
    _controller.add(List.unmodifiable(_bills));
  }

  @override
  Stream<List<BillRx>> streamAll() async* {
    yield List.unmodifiable(_bills);
    yield* _controller.stream;
  }

  @override
  Stream<List<BillRx>> streamForDate(String dateYMD) async* {
    yield _bills.where((b) => b.date == dateYMD).toList();
    yield* _controller.stream.map((list) {
      return list.where((b) => b.date == dateYMD).toList();
    });
  }

  @override
  Future<String> generateNextBillId(String dateYMD) async {
    while (_idLock) {
      await Future.delayed(const Duration(milliseconds: 10));
    }
    _idLock = true;
    try {
      final cleanDate = dateYMD.replaceAll('-', '');
      final prefix = 'BILL-$cleanDate-';
      int maxSeq = 0;
      for (final b in _bills) {
        if (b.id.startsWith(prefix)) {
          final seqStr = b.id.substring(prefix.length);
          final seq = int.tryParse(seqStr) ?? 0;
          if (seq > maxSeq) maxSeq = seq;
        }
      }
      final nextSeq = (maxSeq + 1).toString().padLeft(3, '0');
      return '$prefix$nextSeq';
    } finally {
      _idLock = false;
    }
  }

  @override
  Future<BillRx> createBill(BillRx bill) async {
    final idx = _bills.indexWhere((b) => b.id == bill.id);
    if (idx >= 0) {
      _bills[idx] = bill;
    } else {
      _bills.add(bill);
    }
    _emit();
    return bill;
  }

  @override
  Future<void> updateItems(String billId, List<BillLineItem> items) async {
    final idx = _bills.indexWhere((b) => b.id == billId);
    if (idx >= 0) {
      final bill = _bills[idx];
      if (bill.isPaid) {
        throw StateError('Cannot edit items of a paid bill');
      }
      double newTotal = 0;
      for (final item in items) {
        newTotal += item.amount;
      }
      _bills[idx] = bill.copyWith(
        items: items,
        totalAmount: double.parse(newTotal.toStringAsFixed(2)),
      );
      _emit();
    }
  }

  @override
  Future<void> markAsPaid(String billId, PaymentMethod method) async {
    final idx = _bills.indexWhere((b) => b.id == billId);
    if (idx >= 0) {
      _bills[idx] = _bills[idx].copyWith(
        paymentStatus: PaymentStatus.paid,
        paymentMethod: method,
        paidAt: DateTime.now(),
      );
      _emit();
    }
  }

  @override
  Future<void> markSeen(String billId) async {
    final idx = _bills.indexWhere((b) => b.id == billId);
    if (idx >= 0 && !_bills[idx].isSeenByReceptionist) {
      _bills[idx] = _bills[idx].copyWith(isSeenByReceptionist: true);
      _emit();
    }
  }

  @override
  Future<BillRx?> getById(String billId) async {
    for (final b in _bills) {
      if (b.id == billId) return b;
    }
    return null;
  }

  @override
  Future<void> deleteBill(String billId) async {
    _bills.removeWhere((b) => b.id == billId);
    _emit();
  }

  @override
  Future<void> updateReviewStatus(
    String billId, {
    required String reviewStatus,
    String? rejectionReason,
    bool? storedInPatient,
  }) async {
    final idx = _bills.indexWhere((b) => b.id == billId);
    if (idx >= 0) {
      _bills[idx] = _bills[idx].copyWith(
        reviewStatus: reviewStatus,
        rejectionReason: rejectionReason,
        storedInPatient: storedInPatient ?? _bills[idx].storedInPatient,
      );
      _emit();
    }
  }

  @override
  Future<void> setSentToPatient(String billId, bool sent) async {
    final idx = _bills.indexWhere((b) => b.id == billId);
    if (idx >= 0) {
      _bills[idx] = _bills[idx].copyWith(
        sentToPatient: sent,
        storedInPatient: sent ? true : _bills[idx].storedInPatient,
      );
      _emit();
    }
  }

  @override
  Future<void> clear() async {
    _bills.clear();
    _emit();
  }

  void dispose() {
    _controller.close();
  }
}

