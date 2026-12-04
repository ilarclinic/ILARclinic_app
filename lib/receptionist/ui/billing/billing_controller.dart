import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/bill_rx.dart';
import '../../providers/billing_service.dart';

enum BillingFilterStatus {
  all,
  pending,
  paid,
}

class BillingState {
  final DateTime selectedDate;
  final BillingFilterStatus filterStatus;
  final String searchQuery;
  final String? selectedBillId;

  const BillingState({
    required this.selectedDate,
    this.filterStatus = BillingFilterStatus.all,
    this.searchQuery = '',
    this.selectedBillId,
  });

  String get dateYMD => selectedDate.toIso8601String().split('T')[0];

  BillingState copyWith({
    DateTime? selectedDate,
    BillingFilterStatus? filterStatus,
    String? searchQuery,
    String? selectedBillId,
  }) {
    return BillingState(
      selectedDate: selectedDate ?? this.selectedDate,
      filterStatus: filterStatus ?? this.filterStatus,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedBillId: selectedBillId ?? this.selectedBillId,
    );
  }
}

class BillingDateSummary {
  final double totalBilled;
  final double totalCollected;
  final double totalPending;
  final double collectedCash;
  final double collectedUpi;
  final double collectedCard;

  const BillingDateSummary({
    this.totalBilled = 0,
    this.totalCollected = 0,
    this.totalPending = 0,
    this.collectedCash = 0,
    this.collectedUpi = 0,
    this.collectedCard = 0,
  });
}

class BillingController extends StateNotifier<BillingState> {
  final BillingService _billingService;

  BillingController(this._billingService)
      : super(BillingState(selectedDate: DateTime.now()));

  void setDate(DateTime date) {
    state = state.copyWith(selectedDate: date);
  }

  void setFilterStatus(BillingFilterStatus status) {
    state = state.copyWith(filterStatus: status);
  }

  void setSearchQuery(String q) {
    state = state.copyWith(searchQuery: q);
  }

  void selectBill(String? billId) {
    state = state.copyWith(selectedBillId: billId);
    if (billId != null) {
      _billingService.markSeen(billId);
    }
  }

  Future<void> markAsPaid(String billId, PaymentMethod method) async {
    await _billingService.markAsPaid(billId, method);
  }

  Future<void> updateItems(String billId, List<BillLineItem> items) async {
    await _billingService.updateItems(billId, items);
  }

  Future<void> markSmsSent(String billId) async {
    await _billingService.markSmsSent(billId);
  }

  BillingDateSummary computeSummary(List<BillRx> billsForDate) {
    double billed = 0;
    double collected = 0;
    double pending = 0;
    double cash = 0;
    double upi = 0;
    double card = 0;

    for (final b in billsForDate) {
      billed += b.totalAmount;
      if (b.isPaid) {
        collected += b.totalAmount;
        if (b.paymentMethod == PaymentMethod.cash) cash += b.totalAmount;
        if (b.paymentMethod == PaymentMethod.upi) upi += b.totalAmount;
        if (b.paymentMethod == PaymentMethod.card) card += b.totalAmount;
      } else {
        pending += b.totalAmount;
      }
    }

    return BillingDateSummary(
      totalBilled: billed,
      totalCollected: collected,
      totalPending: pending,
      collectedCash: cash,
      collectedUpi: upi,
      collectedCard: card,
    );
  }

  List<BillRx> sortAndFilterBills(List<BillRx> allBills) {
    final dateYMD = state.dateYMD;
    var list = allBills.where((b) => b.date == dateYMD).toList();

    // Search query
    final query = state.searchQuery.trim().toLowerCase();
    if (query.isNotEmpty) {
      list = list.where((b) {
        return b.patientName.toLowerCase().contains(query) ||
            b.patientPhone.contains(query) ||
            b.id.toLowerCase().contains(query);
      }).toList();
    }

    // Status filter
    if (state.filterStatus != BillingFilterStatus.all) {
      list = list.where((b) {
        if (state.filterStatus == BillingFilterStatus.pending) return b.isPending;
        if (state.filterStatus == BillingFilterStatus.paid) return b.isPaid;
        return true;
      }).toList();
    }

    // Newest first
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }
}

final billingControllerProvider =
    StateNotifierProvider<BillingController, BillingState>((ref) {
  final service = ref.watch(billingServiceProvider);
  return BillingController(service);
});

