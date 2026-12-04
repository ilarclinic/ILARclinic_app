import 'dart:async';
import '../models/bell_call_rx.dart';

abstract class BellCallsRepository {
  Stream<BellCallRx?> watchActiveBellCall();
  Future<void> ringBell(String doctorId, String doctorName);
  Future<void> stopBell([String? doctorId]);
  Future<void> acknowledgeBell(String callId, String staffName);
  Future<void> acknowledgeCall(String callId, [String staffName = 'Reception']);
  Future<void> clear();
}

class LocalBellCallsRepository implements BellCallsRepository {
  BellCallRx? _activeCall;
  final _controller = StreamController<BellCallRx?>.broadcast();

  LocalBellCallsRepository() {
    _emit();
  }

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(_activeCall);
    }
  }

  @override
  Stream<BellCallRx?> watchActiveBellCall() async* {
    yield _activeCall;
    yield* _controller.stream;
  }

  @override
  Future<void> ringBell(String doctorId, String doctorName) async {
    _activeCall = BellCallRx(
      id: 'BELL-${DateTime.now().millisecondsSinceEpoch}',
      doctorId: doctorId,
      doctorName: doctorName,
      createdAt: DateTime.now(),
      status: BellCallStatus.ringing,
    );
    _emit();
  }

  @override
  Future<void> stopBell([String? doctorId]) async {
    if (_activeCall != null &&
        (doctorId == null || _activeCall!.doctorId == doctorId)) {
      _activeCall = _activeCall!.copyWith(
        status: BellCallStatus.stopped,
      );
      _emit();
    }
  }

  @override
  Future<void> acknowledgeBell(String callId, String staffName) async {
    if (_activeCall != null && _activeCall!.id == callId) {
      _activeCall = _activeCall!.copyWith(
        status: BellCallStatus.acknowledged,
        acknowledgedAt: DateTime.now(),
        acknowledgedBy: staffName,
      );
      _emit();
    }
  }

  @override
  Future<void> acknowledgeCall(String callId, [String staffName = 'Reception']) =>
      acknowledgeBell(callId, staffName);

  @override
  Future<void> clear() async {
    _activeCall = null;
    _emit();
  }
}

