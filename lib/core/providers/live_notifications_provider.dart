import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../doctor/providers/doctor_session_provider.dart';
import '../models/notification_item_rx.dart';
import '../repositories/firestore_notifications_repository.dart';
import '../services/notification_service.dart';
import 'session_provider.dart';

final notificationsRepositoryProvider =
    Provider<NotificationsRepository>((ref) {
  return NotificationsRepository();
});

/// Live Stream of notifications for the current active session.
/// Returns an empty stream when unauthenticated to prevent cross-role leakage.
final liveNotificationsStreamProvider =
    StreamProvider<List<NotificationItemRx>>((ref) {
  final session = ref.watch(sessionProvider);
  final repo = ref.watch(notificationsRepositoryProvider);

  if (!session.isAuthenticated) {
    NotificationService().setActiveRecipient(role: null, recipientId: null);
    return const Stream.empty();
  }

  String role = '';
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
    }
  } else if (session.isReceptionist) {
    role = 'receptionist';
    recipientId = 'receptionist';
  } else if (session.isAdmin) {
    role = 'admin';
    recipientId = 'admin';
  }

  if (role.isEmpty) {
    NotificationService().setActiveRecipient(role: null, recipientId: null);
    return const Stream.empty();
  }

  final notifService = NotificationService();
  final shouldSyncToken =
      notifService.activeRole != role || notifService.activeRecipientId != recipientId;
  notifService.setActiveRecipient(
    role: role,
    recipientId: recipientId,
  );
  if (shouldSyncToken) {
    notifService.syncFcmToken(role: role, recipientId: recipientId);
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
