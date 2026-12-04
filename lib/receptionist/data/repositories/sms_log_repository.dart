import 'dart:async';
import '../models/sms_log_rx.dart';

abstract class SmsLogRepository {
  Stream<List<SmsLogRx>> streamAll();
  Future<SmsLogRx> logSms({
    required SmsKind kind,
    required String patientId,
    required String phone,
    required String text,
    required SmsDeliveryState state,
    required String createdBy,
  });
  Future<void> updateState(String logId, SmsDeliveryState state);
  Future<void> clear();
}

// TODO: remove when backend connects
class InMemorySmsLogRepository implements SmsLogRepository {
  final List<SmsLogRx> _logs = [];
  final _controller = StreamController<List<SmsLogRx>>.broadcast();

  InMemorySmsLogRepository() {
    _emit();
  }

  void _emit() {
    _controller.add(List.unmodifiable(_logs));
  }

  @override
  Stream<List<SmsLogRx>> streamAll() async* {
    yield List.unmodifiable(_logs);
    yield* _controller.stream;
  }

  @override
  Future<SmsLogRx> logSms({
    required SmsKind kind,
    required String patientId,
    required String phone,
    required String text,
    required SmsDeliveryState state,
    required String createdBy,
  }) async {
    final entry = SmsLogRx(
      id: 'SMS-${DateTime.now().millisecondsSinceEpoch}',
      kind: kind,
      patientId: patientId,
      phone: phone,
      text: text,
      state: state,
      createdAt: DateTime.now(),
      createdBy: createdBy,
    );
    _logs.add(entry);
    _emit();
    return entry;
  }

  @override
  Future<void> updateState(String logId, SmsDeliveryState state) async {
    final idx = _logs.indexWhere((l) => l.id == logId);
    if (idx >= 0) {
      _logs[idx] = _logs[idx].copyWith(state: state);
      _emit();
    }
  }

  @override
  Future<void> clear() async {
    _logs.clear();
    _emit();
  }

  void dispose() {
    _controller.close();
  }
}

