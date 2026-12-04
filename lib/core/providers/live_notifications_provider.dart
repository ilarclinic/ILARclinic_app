import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../doctor/providers/doctor_session_provider.dart';
import '../models/notification_item_rx.dart';
import '../repositories/firestore_notifications_repository.dart';
import 'session_provider.dart';

final notificationsRepositoryProvider =
    Provider<NotificationsRepository>((ref) {
  return NotificationsRepository();
});

/// Live Stream of notifications for the current active session
final liveNotificationsStreamProvider =
    StreamProvider<List<NotificationItemRx>>((ref) {
  final session = ref.watch(sessionProvider);
  final repo = ref.watch(notificationsRepositoryProvider);

  String role = 'all';
  String recipientId = '';

  if (session.isPatient) {
    role = 'patient';
    recipientId = session.phone;
  } else if (session.isDoctor) {
    role = 'doctor';
    final docSession = ref.watch(doctorSessionProvider);
    if (docSession.id.isNotEmpty) {
      recipientId = docSession.id;
    } else if (SessionNotifier.isRamprasathPhone(session.phone)) {
      recipientId = 'ramprasath';
    } else if (SessionNotifier.isAnuradhaPhone(session.phone)) {
      recipientId = 'anuradha';
    } else if (session.uid.isNotEmpty) {
      recipientId = session.uid;
    } else {
      recipientId = 'ramprasath';
    }
  } else if (session.isReceptionist) {
    role = 'receptionist';
    recipientId = 'receptionist';
  } else if (session.isAdmin) {
    role = 'admin';
    recipientId = 'admin';
  }

  return repo.streamNotifications(
    role: role,
    recipientId: recipientId,
  );
});

final unreadNotificationsCountProvider = Provider<int>((ref) {
  final notifs = ref.watch(liveNotificationsStreamProvider).valueOrNull ?? [];
  return notifs.where((n) => !n.isRead).length;
});
