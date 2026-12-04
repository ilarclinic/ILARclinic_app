import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/surgery_rx.dart';
import '../../data/repositories/staff_repository.dart';
import '../../data/repositories/surgeries_repository.dart';
import '../../providers/receptionist_providers.dart';

enum SurgeryTab {
  needsDate,
  upcoming,
  past,
}

class SurgeriesState {
  final SurgeryTab currentTab;
  final String? selectedDoctorId;
  final String searchQuery;
  final String? selectedSurgeryId;

  const SurgeriesState({
    this.currentTab = SurgeryTab.needsDate,
    this.selectedDoctorId,
    this.searchQuery = '',
    this.selectedSurgeryId,
  });

  SurgeriesState copyWith({
    SurgeryTab? currentTab,
    String? selectedDoctorId,
    bool clearDoctor = false,
    String? searchQuery,
    String? selectedSurgeryId,
  }) {
    return SurgeriesState(
      currentTab: currentTab ?? this.currentTab,
      selectedDoctorId: clearDoctor ? null : (selectedDoctorId ?? this.selectedDoctorId),
      searchQuery: searchQuery ?? this.searchQuery,
      selectedSurgeryId: selectedSurgeryId ?? this.selectedSurgeryId,
    );
  }
}

class SurgeriesController extends StateNotifier<SurgeriesState> {
  final SurgeriesRepository _surgeriesRepo;
  final StaffRepository _staffRepo;

  SurgeriesController(this._surgeriesRepo, this._staffRepo)
      : super(const SurgeriesState());

  void setTab(SurgeryTab tab) {
    state = state.copyWith(currentTab: tab);
  }

  void setDoctor(String? doctorId) {
    if (doctorId == null) {
      state = state.copyWith(clearDoctor: true);
    } else {
      state = state.copyWith(selectedDoctorId: doctorId);
    }
  }

  void setSearchQuery(String q) {
    state = state.copyWith(searchQuery: q);
  }

  void selectSurgery(String? id) {
    state = state.copyWith(selectedSurgeryId: id);
  }

  Future<void> scheduleDate(String surgeryId, DateTime date) async {
    final staff = await _staffRepo.getCurrentStaff();
    await _surgeriesRepo.setDate(
      surgeryId: surgeryId,
      date: date,
      changedBy: staff.name,
    );
  }

  Future<void> markCompleted(String surgeryId) async {
    await _surgeriesRepo.markCompleted(surgeryId);
  }

  Future<void> cancel(String surgeryId, String reason) async {
    await _surgeriesRepo.cancel(surgeryId, reason);
  }

  Future<SurgeryRx> createSurgery(SurgeryRx surgery) async {
    return _surgeriesRepo.createSurgery(surgery);
  }

  bool checkConflict(List<SurgeryRx> all, String doctorId, DateTime date, String location, {String? excludeId}) {
    final sameDaySurgeries = all.where((s) {
      if (s.id == excludeId) return false;
      if (s.doctorId != doctorId) return false;
      if (s.status == SurgeryStatus.cancelled) return false;
      if (s.location.toLowerCase().trim() != location.toLowerCase().trim()) return false;
      if (s.surgeryDate == null) return false;
      return s.surgeryDate!.year == date.year &&
          s.surgeryDate!.month == date.month &&
          s.surgeryDate!.day == date.day;
    });
    return sameDaySurgeries.isNotEmpty;
  }

  List<SurgeryRx> filterSurgeries(List<SurgeryRx> all) {
    var list = List<SurgeryRx>.from(all);

    // Filter by tab
    final now = DateTime.now();
    final todayMidnight = DateTime(now.year, now.month, now.day);

    switch (state.currentTab) {
      case SurgeryTab.needsDate:
        list = list.where((s) => s.isAwaitingDate && s.status != SurgeryStatus.cancelled).toList();
        break;
      case SurgeryTab.upcoming:
        list = list.where((s) {
          if (s.isAwaitingDate) return false;
          if (s.status == SurgeryStatus.cancelled) return false;
          if (s.status == SurgeryStatus.completed) return false;
          if (s.surgeryDate == null) return false;
          return !s.surgeryDate!.isBefore(todayMidnight);
        }).toList();
        break;
      case SurgeryTab.past:
        list = list.where((s) {
          if (s.status == SurgeryStatus.completed || s.status == SurgeryStatus.cancelled) {
            return true;
          }
          if (s.surgeryDate != null && s.surgeryDate!.isBefore(todayMidnight)) {
            return true;
          }
          return false;
        }).toList();
        break;
    }

    // Doctor filter
    if (state.selectedDoctorId != null) {
      list = list.where((s) => s.doctorId == state.selectedDoctorId).toList();
    }

    // Search query
    final query = state.searchQuery.trim().toLowerCase();
    if (query.isNotEmpty) {
      list = list.where((s) {
        return s.patientName.toLowerCase().contains(query) ||
            s.phone.contains(query) ||
            s.procedureName.toLowerCase().contains(query);
      }).toList();
    }

    // Sort by surgery date
    list.sort((a, b) {
      if (a.surgeryDate == null && b.surgeryDate == null) return b.createdAt.compareTo(a.createdAt);
      if (a.surgeryDate == null) return -1;
      if (b.surgeryDate == null) return 1;
      return a.surgeryDate!.compareTo(b.surgeryDate!);
    });

    return list;
  }
}

final surgeriesControllerProvider =
    StateNotifierProvider<SurgeriesController, SurgeriesState>((ref) {
  final sRepo = ref.watch(surgeriesRepositoryProvider);
  final stRepo = ref.watch(staffRepositoryProvider);
  return SurgeriesController(sRepo, stRepo);
});

