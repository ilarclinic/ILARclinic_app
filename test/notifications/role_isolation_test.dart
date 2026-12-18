import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/models/notification_item_rx.dart';
import 'package:ilarclinic/core/providers/live_notifications_provider.dart';
import 'package:ilarclinic/core/providers/session_provider.dart';
import 'package:ilarclinic/core/repositories/firestore_notifications_repository.dart';
import 'package:ilarclinic/core/services/notification_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime.now();

  final mixedNotifications = [
    NotificationItemRx(
      id: 'n_pt_mine',
      recipientRole: 'patient',
      recipientId: '+919898989898',
      title: 'Rx Ready',
      message: 'Your prescription is ready',
      type: 'rx_issued',
      createdAt: now,
    ),
    NotificationItemRx(
      id: 'n_pt_other',
      recipientRole: 'patient',
      recipientId: '+919111111111',
      title: 'Other Patient',
      message: 'For someone else',
      type: 'rx_issued',
      createdAt: now,
    ),
    NotificationItemRx(
      id: 'n_doc_ram',
      recipientRole: 'doctor',
      recipientId: 'ramprasath',
      title: 'New Booking Request',
      message: 'Patient booked with Ramprasath',
      type: 'booking_request',
      createdAt: now,
    ),
    NotificationItemRx(
      id: 'n_doc_anu',
      recipientRole: 'doctor',
      recipientId: 'anuradha',
      title: 'New Booking Request',
      message: 'Patient booked with Anuradha',
      type: 'booking_request',
      createdAt: now,
    ),
    NotificationItemRx(
      id: 'n_doc_empty',
      recipientRole: 'doctor',
      recipientId: '',
      title: 'Malformed Empty Doc',
      message: 'Should never broadcast',
      type: 'walk_in_added',
      createdAt: now,
    ),
    NotificationItemRx(
      id: 'n_recep',
      recipientRole: 'receptionist',
      recipientId: 'receptionist',
      title: 'Call Bell',
      message: 'Doctor calling',
      type: 'bell_call',
      createdAt: now,
    ),
    NotificationItemRx(
      id: 'n_staff',
      recipientRole: 'all_staff',
      recipientId: 'all',
      title: 'Staff Notice',
      message: 'Clinic briefing',
      type: 'general',
      createdAt: now,
    ),
  ];

  group('Cross-Role Notification Isolation', () {
    test('Patient only sees their own patient notifications', () {
      final filtered = NotificationsRepository.filterNotificationsForRecipient(
        items: mixedNotifications,
        role: 'patient',
        recipientId: '+919898989898',
      );

      expect(filtered.map((e) => e.id).toList(), ['n_pt_mine']);
    });

    test(
        'Doctor (ramprasath) only sees their own doctor + all_staff notifications, never empty recipientId or patient/receptionist',
        () {
      final filtered = NotificationsRepository.filterNotificationsForRecipient(
        items: mixedNotifications,
        role: 'doctor',
        recipientId: 'ramprasath',
      );

      expect(
        filtered.map((e) => e.id).toSet(),
        {'n_doc_ram', 'n_staff'},
      );
    });

    test('Receptionist only sees receptionist + all_staff notifications', () {
      final filtered = NotificationsRepository.filterNotificationsForRecipient(
        items: mixedNotifications,
        role: 'receptionist',
        recipientId: 'receptionist',
      );

      expect(
        filtered.map((e) => e.id).toSet(),
        {'n_recep', 'n_staff'},
      );
    });

    test('Unknown or empty role receives zero notifications', () {
      expect(
        NotificationsRepository.filterNotificationsForRecipient(
          items: mixedNotifications,
          role: 'all',
          recipientId: '',
        ),
        isEmpty,
      );
      expect(
        NotificationsRepository.filterNotificationsForRecipient(
          items: mixedNotifications,
          role: '',
          recipientId: '',
        ),
        isEmpty,
      );
    });

    test('Foreground FCM push guard blocks mismatched role pushes and resets on signOut',
        () async {
      final service = NotificationService();
      service.setActiveRecipient(role: 'patient', recipientId: '+919898989898');

      // Doctor push must be blocked on patient device
      expect(
        service.shouldDisplayForegroundPush({
          'recipientRole': 'doctor',
          'recipientId': 'ramprasath',
        }),
        isFalse,
      );

      // Receptionist / all_staff push must be blocked on patient device
      expect(
        service.shouldDisplayForegroundPush({
          'recipientRole': 'receptionist',
          'recipientId': 'receptionist',
        }),
        isFalse,
      );
      expect(
        service.shouldDisplayForegroundPush({
          'recipientRole': 'all_staff',
        }),
        isFalse,
      );

      // Matching patient push is allowed
      expect(
        service.shouldDisplayForegroundPush({
          'recipientRole': 'patient',
          'recipientId': '9898989898',
        }),
        isTrue,
      );

      // Other patient push is blocked
      expect(
        service.shouldDisplayForegroundPush({
          'recipientRole': 'patient',
          'recipientId': '9111111111',
        }),
        isFalse,
      );

      // After signOut, active role is cleared and all pushes are blocked
      await service.clearOnSignOut();
      expect(service.activeRole, isNull);
      expect(service.activeRecipientId, isNull);
      expect(
        service.shouldDisplayForegroundPush({
          'recipientRole': 'patient',
          'recipientId': '9898989898',
        }),
        isFalse,
      );
    });

    test('Unauthenticated session keeps liveNotificationsStreamProvider empty',
        () async {
      final container = ProviderContainer(
        overrides: [
          initialSessionProvider.overrideWithValue(const SessionState()),
        ],
      );
      addTearDown(container.dispose);

      final sub = container.listen(liveNotificationsStreamProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(sub.read().valueOrNull, isNull);
      expect(NotificationService().activeRole, isNull);
    });
  });
}
