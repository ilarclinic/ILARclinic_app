import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/bill_rx.dart';
import '../data/repositories/bills_repository.dart';
import 'receptionist_providers.dart';

class BillingService {
  final BillsRepository _billsRepo;

  BillingService(this._billsRepo);

  Stream<List<BillRx>> streamForDate(String dateYMD) {
    return _billsRepo.streamForDate(dateYMD);
  }

  Stream<List<BillRx>> streamForPatient(String patientId) {
    return _billsRepo.streamAll().map((bills) {
      return bills.where((b) => b.patientId == patientId).toList();
    });
  }

  Future<String> generateNextBillId(String dateYMD) {
    return _billsRepo.generateNextBillId(dateYMD);
  }

  Future<BillRx> createBill(BillRx bill) async {
    final serverStyleBill = bill.copyWith(createdAt: DateTime.now());
    return _billsRepo.createBill(serverStyleBill);
  }

  Future<void> updateItems(String billId, List<BillLineItem> items) {
    return _billsRepo.updateItems(billId, items);
  }

  Future<void> markAsPaid(String billId, PaymentMethod method) {
    return _billsRepo.markAsPaid(billId, method);
  }

  Future<void> markSmsSent(String billId) {
    return _billsRepo.markSmsSent(billId);
  }

  Future<void> markSeen(String billId) {
    return _billsRepo.markSeen(billId);
  }

  Future<BillRx?> getById(String billId) {
    return _billsRepo.getById(billId);
  }
}

final billingServiceProvider = Provider<BillingService>((ref) {
  final repo = ref.watch(billsRepositoryProvider);
  return BillingService(repo);
});

