import 'dart:async';
import '../models/prescription_rx.dart';

abstract class PrescriptionsRepository {
  Stream<List<PrescriptionRx>> watchPrescriptions();
  Future<List<PrescriptionRx>> getPrescriptions();
  Future<void> savePrescription(PrescriptionRx prescription);
  Future<void> sendToPatient(String prescriptionId);
  Future<void> unsendPrescription(String prescriptionId);
  Future<PrescriptionRx?> getPrescriptionByVisit(String visitId);
  Future<List<PrescriptionRx>> getPrescriptionsByPatient(String patientId);
}

class LocalPrescriptionsRepository implements PrescriptionsRepository {
  final List<PrescriptionRx> _prescriptions = [];
  final _controller = StreamController<List<PrescriptionRx>>.broadcast();

  LocalPrescriptionsRepository() {
    _emit();
  }

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(List.unmodifiable(_prescriptions));
    }
  }

  @override
  Stream<List<PrescriptionRx>> watchPrescriptions() async* {
    yield List.unmodifiable(_prescriptions);
    yield* _controller.stream;
  }

  @override
  Future<List<PrescriptionRx>> getPrescriptions() async =>
      List.unmodifiable(_prescriptions);

  @override
  Future<void> savePrescription(PrescriptionRx prescription) async {
    final idx = _prescriptions.indexWhere((p) => p.id == prescription.id);
    if (idx >= 0) {
      _prescriptions[idx] = prescription;
    } else {
      _prescriptions.insert(0, prescription);
    }
    _emit();
  }

  @override
  Future<void> sendToPatient(String prescriptionId) async {
    final idx = _prescriptions.indexWhere((p) => p.id == prescriptionId);
    if (idx >= 0) {
      _prescriptions[idx] = _prescriptions[idx].copyWith(
        status: PrescriptionStatus.sent,
        sentAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      _emit();
    }
  }

  @override
  Future<void> unsendPrescription(String prescriptionId) async {
    final idx = _prescriptions.indexWhere((p) => p.id == prescriptionId);
    if (idx >= 0) {
      _prescriptions[idx] = _prescriptions[idx].copyWith(
        status: PrescriptionStatus.draft,
        clearSentAt: true,
        updatedAt: DateTime.now(),
      );
      _emit();
    }
  }

  @override
  Future<PrescriptionRx?> getPrescriptionByVisit(String visitId) async {
    return _prescriptions.where((p) => p.visitId == visitId).firstOrNull;
  }

  @override
  Future<List<PrescriptionRx>> getPrescriptionsByPatient(String patientId) async {
    return _prescriptions
        .where((p) => p.patientId == patientId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }
}

