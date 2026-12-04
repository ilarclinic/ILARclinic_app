import 'dart:async';
import '../models/patient_rx.dart';

abstract class PatientsRepository {
  Stream<List<PatientRx>> streamPatients();
  Future<PatientRx?> findByPhone(String rawPhone);
  Future<PatientRx?> getById(String id);
  Future<PatientRx> upsert(PatientRx patient);
  Future<void> markRegistrationFeeBilled(String patientId);
  Future<void> clear();
}

// TODO: remove when backend connects
class InMemoryPatientsRepository implements PatientsRepository {
  final List<PatientRx> _patients = [];
  final _controller = StreamController<List<PatientRx>>.broadcast();

  InMemoryPatientsRepository() {
    _emit();
  }

  void _emit() {
    _controller.add(List.unmodifiable(_patients));
  }

  static String normalizePhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 10) return '+91$digits';
    if (digits.length == 12 && digits.startsWith('91')) return '+$digits';
    return raw.trim();
  }

  @override
  Stream<List<PatientRx>> streamPatients() async* {
    yield List.unmodifiable(_patients);
    yield* _controller.stream;
  }

  @override
  Future<PatientRx?> findByPhone(String rawPhone) async {
    final norm = normalizePhone(rawPhone);
    for (final p in _patients) {
      if (normalizePhone(p.phone) == norm) {
        return p;
      }
    }
    return null;
  }

  @override
  Future<PatientRx?> getById(String id) async {
    for (final p in _patients) {
      if (p.id == id) return p;
    }
    return null;
  }

  @override
  Future<PatientRx> upsert(PatientRx patient) async {
    final index = _patients.indexWhere((p) => p.id == patient.id || normalizePhone(p.phone) == normalizePhone(patient.phone));
    if (index >= 0) {
      _patients[index] = patient;
    } else {
      _patients.add(patient);
    }
    _emit();
    return patient;
  }

  @override
  Future<void> markRegistrationFeeBilled(String patientId) async {
    final index = _patients.indexWhere((p) => p.id == patientId);
    if (index >= 0) {
      _patients[index] = _patients[index].copyWith(registrationFeeBilled: true);
      _emit();
    }
  }

  @override
  Future<void> clear() async {
    _patients.clear();
    _emit();
  }

  void dispose() {
    _controller.close();
  }
}

