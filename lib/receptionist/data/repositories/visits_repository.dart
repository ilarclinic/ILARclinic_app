import 'dart:async';
import '../../../core/models/visit_vitals.dart';
import '../models/visit_rx.dart';

abstract class VisitsRepository {
  Stream<List<VisitRx>> streamAll();
  Stream<List<VisitRx>> streamForDate(String dateYMD);
  Future<VisitRx> createWalkIn({
    required String patientId,
    required String patientName,
    required String phone,
    required String ageLabel,
    required String gender,
    required String doctorId,
    required String doctorName,
    required String dateYMD,
    String? reason,
    VisitVitals? vitals,
    required String createdBy,
  });
  Future<VisitRx> upsertVisit(VisitRx visit);
  Future<void> checkIn(String visitId, {VisitVitals? vitals});
  Future<void> setUrgent(String visitId, bool isUrgent);
  Future<void> markNoShow(String visitId);
  Future<void> cancel(String visitId, String reason);
  Future<void> setStatus(String visitId, VisitStatus status);
  Future<void> startConsultation(String visitId);
  Future<void> complete(String visitId, {bool hasPrescription = false});
  Future<void> undoComplete(String visitId);
  Future<VisitRx> createVisit(VisitRx visit);
  Future<List<VisitRx>> getTodayQueueForPatient(String patientId, String dateYMD);
  Future<void> clear();
}

// TODO: remove when backend connects
class InMemoryVisitsRepository implements VisitsRepository {
  final List<VisitRx> _visits = [];
  final _controller = StreamController<List<VisitRx>>.broadcast();
  bool _tokenLock = false;

  InMemoryVisitsRepository() {
    _emit();
  }

  void _emit() {
    _controller.add(List.unmodifiable(_visits));
  }

  @override
  Stream<List<VisitRx>> streamAll() async* {
    yield List.unmodifiable(_visits);
    yield* _controller.stream;
  }

  @override
  Stream<List<VisitRx>> streamForDate(String dateYMD) async* {
    yield _visits.where((v) => v.date == dateYMD).toList();
    yield* _controller.stream.map((list) {
      return list.where((v) => v.date == dateYMD).toList();
    });
  }

  @override
  Future<VisitRx> createWalkIn({
    required String patientId,
    required String patientName,
    required String phone,
    required String ageLabel,
    required String gender,
    required String doctorId,
    required String doctorName,
    required String dateYMD,
    String? reason,
    VisitVitals? vitals,
    required String createdBy,
  }) async {
    // Atomic token calculation lock
    while (_tokenLock) {
      await Future.delayed(const Duration(milliseconds: 10));
    }
    _tokenLock = true;

    try {
      final sameDocVisits = _visits.where((v) => v.date == dateYMD && v.doctorId == doctorId);
      int maxToken = 0;
      for (final v in sameDocVisits) {
        if (v.tokenNo > maxToken) maxToken = v.tokenNo;
      }
      final nextToken = maxToken + 1;
      final now = DateTime.now();

      final newVisit = VisitRx(
        id: 'VISIT-${dateYMD.replaceAll('-', '')}-${DateTime.now().millisecondsSinceEpoch % 100000}',
        patientId: patientId,
        patientName: patientName,
        phone: phone,
        ageLabel: ageLabel,
        gender: gender,
        doctorId: doctorId,
        doctorName: doctorName,
        date: dateYMD,
        source: VisitSource.walkin,
        checkInAt: now,
        tokenNo: nextToken,
        status: VisitStatus.waiting,
        isUrgent: false,
        reason: reason,
        vitals: vitals,
        createdBy: createdBy,
        createdAt: now,
        updatedAt: now,
      );

      _visits.add(newVisit);
      _emit();
      return newVisit;
    } finally {
      _tokenLock = false;
    }
  }

  @override
  Future<VisitRx> upsertVisit(VisitRx visit) async {
    final idx = _visits.indexWhere((v) => v.id == visit.id);
    if (idx >= 0) {
      _visits[idx] = visit.copyWith(updatedAt: DateTime.now());
    } else {
      _visits.add(visit);
    }
    _emit();
    return visit;
  }

  @override
  Future<void> checkIn(String visitId, {VisitVitals? vitals}) async {
    final idx = _visits.indexWhere((v) => v.id == visitId);
    if (idx >= 0) {
      _visits[idx] = _visits[idx].copyWith(
        checkInAt: DateTime.now(),
        status: VisitStatus.waiting,
        vitals: (vitals != null && vitals.hasAnyValue) ? vitals : null,
        updatedAt: DateTime.now(),
      );
      _emit();
    }
  }

  @override
  Future<void> setUrgent(String visitId, bool isUrgent) async {
    final idx = _visits.indexWhere((v) => v.id == visitId);
    if (idx >= 0) {
      _visits[idx] = _visits[idx].copyWith(
        isUrgent: isUrgent,
        updatedAt: DateTime.now(),
      );
      _emit();
    }
  }

  @override
  Future<void> markNoShow(String visitId) async {
    final idx = _visits.indexWhere((v) => v.id == visitId);
    if (idx >= 0) {
      _visits[idx] = _visits[idx].copyWith(
        status: VisitStatus.noShow,
        updatedAt: DateTime.now(),
      );
      _emit();
    }
  }

  @override
  Future<void> cancel(String visitId, String reason) async {
    final idx = _visits.indexWhere((v) => v.id == visitId);
    if (idx >= 0) {
      _visits[idx] = _visits[idx].copyWith(
        status: VisitStatus.cancelled,
        cancelReason: reason,
        updatedAt: DateTime.now(),
      );
      _emit();
    }
  }

  @override
  Future<void> setStatus(String visitId, VisitStatus status) async {
    final idx = _visits.indexWhere((v) => v.id == visitId);
    if (idx >= 0) {
      _visits[idx] = _visits[idx].copyWith(
        status: status,
        updatedAt: DateTime.now(),
      );
      _emit();
    }
  }

  @override
  Future<void> startConsultation(String visitId) async {
    await setStatus(visitId, VisitStatus.inConsultation);
  }

  @override
  Future<void> complete(String visitId, {bool hasPrescription = false}) async {
    await setStatus(visitId, VisitStatus.completed);
  }

  @override
  Future<void> undoComplete(String visitId) async {
    await setStatus(visitId, VisitStatus.waiting);
  }

  @override
  Future<VisitRx> createVisit(VisitRx visit) => upsertVisit(visit);

  @override
  Future<List<VisitRx>> getTodayQueueForPatient(String patientId, String dateYMD) async {
    return _visits.where((v) => v.patientId == patientId && v.date == dateYMD).toList();
  }

  @override
  Future<void> clear() async {
    _visits.clear();
    _emit();
  }

  void dispose() {
    _controller.close();
  }
}

