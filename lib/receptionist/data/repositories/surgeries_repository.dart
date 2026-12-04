import 'dart:async';
import '../models/surgery_rx.dart';

abstract class SurgeriesRepository {
  Stream<List<SurgeryRx>> streamAll();
  Future<SurgeryRx> createSurgery(SurgeryRx surgery);
  Future<SurgeryRx> upsertFromDoctor({
    required String patientId,
    required String patientName,
    required String phone,
    required String doctorId,
    required String doctorName,
    String? visitId,
    required String procedureName,
    required String procedureType,
    DateTime? surgeryDate,
    required bool askReceptionistForDate,
    required String location,
    String? notes,
  });
  Future<void> setDate({
    required String surgeryId,
    required DateTime date,
    required String changedBy,
  });
  Future<void> markCompleted(String surgeryId);
  Future<void> cancel(String surgeryId, String reason);
  Future<void> clear();
}

// TODO: remove when backend connects
class InMemorySurgeriesRepository implements SurgeriesRepository {
  final List<SurgeryRx> _surgeries = [];
  final _controller = StreamController<List<SurgeryRx>>.broadcast();

  InMemorySurgeriesRepository() {
    _emit();
  }

  void _emit() {
    _controller.add(List.unmodifiable(_surgeries));
  }

  @override
  Stream<List<SurgeryRx>> streamAll() async* {
    yield List.unmodifiable(_surgeries);
    yield* _controller.stream;
  }

  @override
  Future<SurgeryRx> createSurgery(SurgeryRx surgery) async {
    final idx = _surgeries.indexWhere((s) => s.id == surgery.id);
    if (idx >= 0) {
      _surgeries[idx] = surgery;
    } else {
      _surgeries.add(surgery);
    }
    _emit();
    return surgery;
  }

  @override
  Future<SurgeryRx> upsertFromDoctor({
    required String patientId,
    required String patientName,
    required String phone,
    required String doctorId,
    required String doctorName,
    String? visitId,
    required String procedureName,
    required String procedureType,
    DateTime? surgeryDate,
    required bool askReceptionistForDate,
    required String location,
    String? notes,
  }) async {
    final now = DateTime.now();
    final dateStatus = (askReceptionistForDate || surgeryDate == null)
        ? SurgeryDateStatus.awaitingReception
        : SurgeryDateStatus.scheduled;

    final newSurgery = SurgeryRx(
      id: 'SURG-${now.millisecondsSinceEpoch}',
      patientId: patientId,
      patientName: patientName,
      phone: phone,
      doctorId: doctorId,
      doctorName: doctorName,
      visitId: visitId,
      procedureName: procedureName,
      procedureType: procedureType,
      surgeryDate: surgeryDate,
      dateStatus: dateStatus,
      location: location,
      notes: notes,
      source: SurgerySource.doctor,
      status: SurgeryStatus.scheduled,
      dateHistory: surgeryDate != null
          ? [
              SurgeryDateHistoryEntry(
                date: surgeryDate,
                changedBy: doctorName,
                changedAt: now,
              )
            ]
          : const [],
      createdAt: now,
      createdBy: doctorName,
      updatedAt: now,
    );

    _surgeries.add(newSurgery);
    _emit();
    return newSurgery;
  }

  @override
  Future<void> setDate({
    required String surgeryId,
    required DateTime date,
    required String changedBy,
  }) async {
    final idx = _surgeries.indexWhere((s) => s.id == surgeryId);
    if (idx >= 0) {
      final s = _surgeries[idx];
      final history = List<SurgeryDateHistoryEntry>.from(s.dateHistory);
      history.add(
        SurgeryDateHistoryEntry(
          date: date,
          changedBy: changedBy,
          changedAt: DateTime.now(),
        ),
      );

      _surgeries[idx] = s.copyWith(
        surgeryDate: date,
        dateStatus: SurgeryDateStatus.scheduled,
        dateHistory: history,
        updatedAt: DateTime.now(),
      );
      _emit();
    }
  }

  @override
  Future<void> markCompleted(String surgeryId) async {
    final idx = _surgeries.indexWhere((s) => s.id == surgeryId);
    if (idx >= 0) {
      _surgeries[idx] = _surgeries[idx].copyWith(
        status: SurgeryStatus.completed,
        updatedAt: DateTime.now(),
      );
      _emit();
    }
  }

  @override
  Future<void> cancel(String surgeryId, String reason) async {
    final idx = _surgeries.indexWhere((s) => s.id == surgeryId);
    if (idx >= 0) {
      _surgeries[idx] = _surgeries[idx].copyWith(
        status: SurgeryStatus.cancelled,
        notes: sWithReason(_surgeries[idx].notes, reason),
        updatedAt: DateTime.now(),
      );
      _emit();
    }
  }

  String sWithReason(String? existing, String reason) {
    if (existing == null || existing.isEmpty) {
      return 'Cancelled: $reason';
    }
    return '$existing | Cancelled: $reason';
  }

  @override
  Future<void> clear() async {
    _surgeries.clear();
    _emit();
  }

  void dispose() {
    _controller.close();
  }
}

