import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/bill_rx.dart';
import '../../providers/billing_service.dart';

enum BillingFilterStatus {
  all,
  pending,
  paid,
}

enum BillingDateScope {
  day,
  week,
  month,
  all,
}

class BillingState {
  final DateTime selectedDate;
  final BillingDateScope? dateScope;
  final BillingFilterStatus filterStatus;
  final String? selectedDoctor;
  final String? selectedPatient;
  final String searchQuery;
  final String? selectedBillId;

  const BillingState({
    required this.selectedDate,
    this.dateScope = BillingDateScope.day,
    this.filterStatus = BillingFilterStatus.all,
    this.selectedDoctor,
    this.selectedPatient,
    this.searchQuery = '',
    this.selectedBillId,
  });

  BillingDateScope get effectiveDateScope => dateScope ?? BillingDateScope.day;

  String get dateYMD =>
      '${selectedDate.year}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}';

  BillingState copyWith({
    DateTime? selectedDate,
    BillingDateScope? dateScope,
    BillingFilterStatus? filterStatus,
    String? selectedDoctor,
    bool clearDoctor = false,
    String? selectedPatient,
    bool clearPatient = false,
    String? searchQuery,
    String? selectedBillId,
  }) {
    return BillingState(
      selectedDate: selectedDate ?? this.selectedDate,
      dateScope: dateScope ?? this.dateScope,
      filterStatus: filterStatus ?? this.filterStatus,
      selectedDoctor:
          clearDoctor ? null : (selectedDoctor ?? this.selectedDoctor),
      selectedPatient:
          clearPatient ? null : (selectedPatient ?? this.selectedPatient),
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

  void setDateScope(BillingDateScope scope) {
    state = state.copyWith(dateScope: scope);
  }

  void setFilterStatus(BillingFilterStatus status) {
    state = state.copyWith(filterStatus: status);
  }

  void setDoctorFilter(String? doctorName) {
    if (doctorName == null || doctorName.isEmpty) {
      state = state.copyWith(clearDoctor: true);
    } else {
      state = state.copyWith(selectedDoctor: doctorName);
    }
  }

  void setPatientFilter(String? patientKey) {
    if (patientKey == null || patientKey.isEmpty) {
      state = state.copyWith(clearPatient: true);
    } else {
      state = state.copyWith(selectedPatient: patientKey);
    }
  }

  void clearAllFilters() {
    state = state.copyWith(
      dateScope: BillingDateScope.day,
      filterStatus: BillingFilterStatus.all,
      clearDoctor: true,
      clearPatient: true,
      searchQuery: '',
    );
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
    final anchor = DateTime(
      state.selectedDate.year,
      state.selectedDate.month,
      state.selectedDate.day,
    );
    final dateYMD = state.dateYMD;

    var list = allBills.where((b) {
      switch (state.effectiveDateScope) {
        case BillingDateScope.day:
          return b.date == dateYMD;
        case BillingDateScope.week:
          final billDate = DateTime.tryParse(b.date);
          if (billDate == null) return false;
          final d = DateTime(billDate.year, billDate.month, billDate.day);
          final weekStart =
              anchor.subtract(Duration(days: anchor.weekday - 1));
          final weekEnd = weekStart.add(const Duration(days: 6));
          return !d.isBefore(weekStart) && !d.isAfter(weekEnd);
        case BillingDateScope.month:
          final billDate = DateTime.tryParse(b.date);
          if (billDate == null) {
            return b.date.startsWith(
              '${anchor.year}-${anchor.month.toString().padLeft(2, '0')}',
            );
          }
          return billDate.year == anchor.year && billDate.month == anchor.month;
        case BillingDateScope.all:
          return true;
      }
    }).toList();

    // Doctor filter
    final docFilter = state.selectedDoctor?.trim().toLowerCase();
    if (docFilter != null && docFilter.isNotEmpty) {
      list = list.where((b) {
        return b.doctorName.trim().toLowerCase() == docFilter ||
            b.doctorName.trim().toLowerCase().contains(docFilter);
      }).toList();
    }

    // Patient filter
    final patFilter = state.selectedPatient?.trim().toLowerCase();
    if (patFilter != null && patFilter.isNotEmpty) {
      list = list.where((b) {
        return b.patientId.toLowerCase() == patFilter ||
            b.patientName.trim().toLowerCase() == patFilter;
      }).toList();
    }

    // Search query
    final query = state.searchQuery.trim().toLowerCase();
    if (query.isNotEmpty) {
      list = list.where((b) {
        return b.patientName.toLowerCase().contains(query) ||
            b.patientPhone.contains(query) ||
            b.doctorName.toLowerCase().contains(query) ||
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

