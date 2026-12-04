import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/notification_model.dart';

class NotificationsNotifier extends StateNotifier<List<NotificationItem>> {
  NotificationsNotifier()
      : super([
          NotificationItem(
            id: 'notif_welcome',
            title: 'Welcome to ILAR Clinic',
            message:
                'Your account has been setup. You can now book appointments and manage records directly from your phone.',
            timestamp: DateTime.now().subtract(const Duration(minutes: 30)),
            type: NotificationType.general,
            isRead: false,
          ),
        ]);

  int get unreadCount => state.where((n) => !n.isRead).length;

  void addNotification(NotificationItem item) {
    state = [item, ...state];
  }

  void markAsRead(String id) {
    state = [
      for (final n in state)
        if (n.id == id) n.copyWith(isRead: true) else n,
    ];
  }

  void markAllAsRead() {
    state = [
      for (final n in state) n.copyWith(isRead: true),
    ];
  }
}

final notificationsProvider =
    StateNotifierProvider<NotificationsNotifier, List<NotificationItem>>((ref) {
  return NotificationsNotifier();
});
