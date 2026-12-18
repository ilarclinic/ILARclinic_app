import 'dart:async';
import '../models/doctor_clinic_rx.dart';

abstract class DoctorClinicsRepository {
  Stream<List<DoctorClinicRx>> watchClinicsForDoctor(String doctorId);
  Stream<List<DoctorClinicRx>> watchAllClinics();
  Future<List<DoctorClinicRx>> getClinicsForDoctor(String doctorId);
  Future<void> saveClinic(DoctorClinicRx clinic);
  Future<void> deleteClinic(String clinicId);
  Future<void> toggleClinicActive(String clinicId, bool isActive);
}

class LocalDoctorClinicsRepository implements DoctorClinicsRepository {
  final List<DoctorClinicRx> _items = [];
  final _controller = StreamController<List<DoctorClinicRx>>.broadcast();

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(List.unmodifiable(_items));
    }
  }

  @override
  Stream<List<DoctorClinicRx>> watchClinicsForDoctor(String doctorId) async* {
    yield _items.where((c) => c.doctorId == doctorId).toList();
    yield* _controller.stream.map(
      (list) => list.where((c) => c.doctorId == doctorId).toList(),
    );
  }

  @override
  Stream<List<DoctorClinicRx>> watchAllClinics() async* {
    yield List.unmodifiable(_items);
    yield* _controller.stream;
  }

  @override
  Future<List<DoctorClinicRx>> getClinicsForDoctor(String doctorId) async {
    return _items.where((c) => c.doctorId == doctorId).toList();
  }

  @override
  Future<void> saveClinic(DoctorClinicRx clinic) async {
    final idx = _items.indexWhere((c) => c.id == clinic.id);
    if (idx >= 0) {
      _items[idx] = clinic;
    } else {
      _items.add(clinic);
    }
    _emit();
  }

  @override
  Future<void> deleteClinic(String clinicId) async {
    _items.removeWhere((c) => c.id == clinicId);
    _emit();
  }

  @override
  Future<void> toggleClinicActive(String clinicId, bool isActive) async {
    final idx = _items.indexWhere((c) => c.id == clinicId);
    if (idx >= 0) {
      _items[idx] = _items[idx].copyWith(
        isActive: isActive,
        updatedAt: DateTime.now(),
      );
      _emit();
    }
  }
}
