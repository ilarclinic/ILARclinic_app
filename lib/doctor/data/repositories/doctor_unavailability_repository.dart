import 'dart:async';
import '../models/doctor_unavailability_rx.dart';

abstract class DoctorUnavailabilityRepository {
  Stream<List<DoctorUnavailabilityRx>> watchUnavailability(String doctorId);
  Future<List<DoctorUnavailabilityRx>> getUnavailability(String doctorId);
  Future<void> markUnavailable({
    required String doctorId,
    required String doctorName,
    required List<String> dates,
    required String reason,
    required bool closeBooking,
    required bool cancelAppointments,
  });
  Future<void> reopenDate(String doctorId, String date);
  Future<bool> isDoctorUnavailable(String doctorId, String date);
}

class LocalDoctorUnavailabilityRepository implements DoctorUnavailabilityRepository {
  final List<DoctorUnavailabilityRx> _unavailabilityList = [];
  final _controller = StreamController<List<DoctorUnavailabilityRx>>.broadcast();

  LocalDoctorUnavailabilityRepository() {
    _emit();
  }

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(List.unmodifiable(_unavailabilityList));
    }
  }

  @override
  Stream<List<DoctorUnavailabilityRx>> watchUnavailability(String doctorId) async* {
    yield _unavailabilityList.where((u) => u.doctorId == doctorId).toList();
    yield* _controller.stream.map((list) {
      return list.where((u) => u.doctorId == doctorId).toList();
    });
  }

  @override
  Future<List<DoctorUnavailabilityRx>> getUnavailability(String doctorId) async {
    return _unavailabilityList.where((u) => u.doctorId == doctorId).toList();
  }

  @override
  Future<void> markUnavailable({
    required String doctorId,
    required String doctorName,
    required List<String> dates,
    required String reason,
    required bool closeBooking,
    required bool cancelAppointments,
  }) async {
    final now = DateTime.now();
    for (final date in dates) {
      _unavailabilityList.removeWhere((u) => u.doctorId == doctorId && u.date == date);
      _unavailabilityList.add(
        DoctorUnavailabilityRx(
          id: 'UNAVAIL-${now.millisecondsSinceEpoch}-$date',
          doctorId: doctorId,
          doctorName: doctorName,
          date: date,
          reason: reason,
          closeBooking: closeBooking,
          cancelAppointments: cancelAppointments,
          createdAt: now,
        ),
      );
    }
    _emit();
  }

  @override
  Future<void> reopenDate(String doctorId, String date) async {
    _unavailabilityList.removeWhere((u) => u.doctorId == doctorId && u.date == date);
    _emit();
  }

  @override
  Future<bool> isDoctorUnavailable(String doctorId, String date) async {
    return _unavailabilityList.any((u) => u.doctorId == doctorId && u.date == date);
  }
}

