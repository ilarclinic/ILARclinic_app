import 'dart:async';
import '../models/staff_rx.dart';

abstract class StaffRepository {
  Stream<StaffRx> streamCurrentStaff();
  Future<StaffRx> getCurrentStaff();
  Future<void> updateStaff(StaffRx staff);
  Future<void> updateSettings(StaffSettings settings);
  Future<void> clear();
}

// TODO: remove when backend connects
class InMemoryStaffRepository implements StaffRepository {
  StaffRx _staff = const StaffRx(
    id: 'STAFF-001',
    name: 'Receptionist',
    phone: '+91 98765 43210',
    role: 'Receptionist',
    language: 'English',
    settings: StaffSettings(
      paperSize: PaperSize.a4,
      includeLogo: true,
      notifySound: true,
      defaultQueueView: 'all',
    ),
  );

  final _controller = StreamController<StaffRx>.broadcast();

  InMemoryStaffRepository() {
    _emit();
  }

  void _emit() {
    _controller.add(_staff);
  }

  @override
  Stream<StaffRx> streamCurrentStaff() async* {
    yield _staff;
    yield* _controller.stream;
  }

  @override
  Future<StaffRx> getCurrentStaff() async => _staff;

  @override
  Future<void> updateStaff(StaffRx staff) async {
    _staff = staff;
    _emit();
  }

  @override
  Future<void> updateSettings(StaffSettings settings) async {
    _staff = _staff.copyWith(settings: settings);
    _emit();
  }

  @override
  Future<void> clear() async {
    _staff = const StaffRx(
      id: 'STAFF-001',
      name: 'Receptionist',
      phone: '+91 98765 43210',
      role: 'Receptionist',
    );
    _emit();
  }

  void dispose() {
    _controller.close();
  }
}

