import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/visit_rx.dart';
import '../../data/repositories/visits_repository.dart';
import '../../providers/receptionist_providers.dart';

enum QueueFilterStatus {
  all,
  waiting,
  booked,
  inConsultation,
  completed,
  cancelledOrNoShow,
}

class QueueState {
  final DateTime selectedDate;
  final String? selectedDoctorId; // null = all
  final QueueFilterStatus filterStatus;
  final String searchQuery;
  final String? selectedVisitId;

  const QueueState({
    required this.selectedDate,
    this.selectedDoctorId,
    this.filterStatus = QueueFilterStatus.all,
    this.searchQuery = '',
    this.selectedVisitId,
  });

  String get dateYMD => selectedDate.toIso8601String().split('T')[0];

  bool get isToday {
    final now = DateTime.now();
    return selectedDate.year == now.year &&
        selectedDate.month == now.month &&
        selectedDate.day == now.day;
  }

  QueueState copyWith({
    DateTime? selectedDate,
    String? selectedDoctorId,
    bool clearDoctor = false,
    QueueFilterStatus? filterStatus,
    String? searchQuery,
    String? selectedVisitId,
  }) {
    return QueueState(
      selectedDate: selectedDate ?? this.selectedDate,
      selectedDoctorId: clearDoctor ? null : (selectedDoctorId ?? this.selectedDoctorId),
      filterStatus: filterStatus ?? this.filterStatus,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedVisitId: selectedVisitId ?? this.selectedVisitId,
    );
  }
}

class QueueController extends StateNotifier<QueueState> {
  final VisitsRepository _visitsRepo;

  QueueController(this._visitsRepo)
      : super(QueueState(selectedDate: DateTime.now()));

  void setDate(DateTime date) {
    state = state.copyWith(selectedDate: date);
  }

  void setDoctor(String? doctorId) {
    if (doctorId == null) {
      state = state.copyWith(clearDoctor: true);
    } else {
      state = state.copyWith(selectedDoctorId: doctorId);
    }
  }

  void setFilterStatus(QueueFilterStatus status) {
    state = state.copyWith(filterStatus: status);
  }

  void setSearchQuery(String q) {
    state = state.copyWith(searchQuery: q);
  }

  void selectVisit(String? visitId) {
    state = state.copyWith(selectedVisitId: visitId);
  }

  Future<void> checkIn(String visitId) async {
    await _visitsRepo.checkIn(visitId);
  }

  Future<void> markUrgent(String visitId, bool isUrgent) async {
    await _visitsRepo.setUrgent(visitId, isUrgent);
  }

  Future<void> markNoShow(String visitId) async {
    await _visitsRepo.markNoShow(visitId);
  }

  Future<void> cancel(String visitId, String reason) async {
    await _visitsRepo.cancel(visitId, reason);
  }

  List<VisitRx> sortAndFilterVisits(List<VisitRx> all) {
    final dateYMD = state.dateYMD;
    var list = all.where((v) => v.date == dateYMD).toList();

    // Doctor filter
    if (state.selectedDoctorId != null) {
      list = list.where((v) => v.doctorId == state.selectedDoctorId).toList();
    }

    // Search query
    final query = state.searchQuery.trim().toLowerCase();
    if (query.isNotEmpty) {
      list = list.where((v) {
        return v.patientName.toLowerCase().contains(query) ||
            v.phone.contains(query) ||
            v.tokenNo.toString() == query;
      }).toList();
    }

    // Status filter
    if (state.filterStatus != QueueFilterStatus.all) {
      list = list.where((v) {
        switch (state.filterStatus) {
          case QueueFilterStatus.waiting:
            return v.status == VisitStatus.waiting;
          case QueueFilterStatus.booked:
            return v.status == VisitStatus.booked;
          case QueueFilterStatus.inConsultation:
            return v.status == VisitStatus.inConsultation;
          case QueueFilterStatus.completed:
            return v.status == VisitStatus.completed;
          case QueueFilterStatus.cancelledOrNoShow:
            return v.status == VisitStatus.cancelled || v.status == VisitStatus.noShow;
          case QueueFilterStatus.all:
            return true;
        }
      }).toList();
    }

    // Spec sorting order:
    // 1. In consultation
    // 2. Waiting (urgent first, then effective time)
    // 3. Booked (by slot start)
    // 4. Done / Cancelled / No-show
    list.sort((a, b) {
      int score(VisitRx v) {
        if (v.status == VisitStatus.inConsultation) return 0;
        if (v.status == VisitStatus.waiting) return v.isUrgent ? 1 : 2;
        if (v.status == VisitStatus.booked) return 3;
        return 4; // completed, cancelled, no_show
      }

      final sA = score(a);
      final sB = score(b);
      if (sA != sB) return sA.compareTo(sB);

      if (a.status == VisitStatus.waiting && b.status == VisitStatus.waiting) {
        final tA = a.checkInAt ?? a.createdAt;
        final tB = b.checkInAt ?? b.createdAt;
        return tA.compareTo(tB);
      }

      if (a.status == VisitStatus.booked && b.status == VisitStatus.booked) {
        final tA = a.slotStart ?? a.createdAt;
        final tB = b.slotStart ?? b.createdAt;
        return tA.compareTo(tB);
      }

      return a.tokenNo.compareTo(b.tokenNo);
    });

    return list;
  }
}

final queueControllerProvider =
    StateNotifierProvider<QueueController, QueueState>((ref) {
  final repo = ref.watch(visitsRepositoryProvider);
  return QueueController(repo);
});

