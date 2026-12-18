import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/models/notification_item_rx.dart';
import 'package:ilarclinic/core/providers/live_notifications_provider.dart';
import 'package:ilarclinic/core/routing/notification_route_resolver.dart';
import 'package:ilarclinic/doctor/ui/notifications/doctor_notifications_tab.dart';
import 'package:ilarclinic/receptionist/data/models/visit_rx.dart';
import 'package:ilarclinic/receptionist/providers/receptionist_providers.dart';
import 'package:ilarclinic/receptionist/ui/notifications/receptionist_notifications_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Doctor & Receptionist Notification Shell Route Isolation Tests', () {
    test('ShellRoutes contains doctor and receptionist notifications tabs', () {
      expect(NotificationRouteResolver.isShellRoute('/doctor/notifications'), isTrue);
      expect(NotificationRouteResolver.isShellRoute('/receptionist/notifications'), isTrue);
      expect(NotificationRouteResolver.isShellRoute('/doctor/appointments'), isTrue);
      expect(NotificationRouteResolver.isShellRoute('/receptionist/queue'), isTrue);
    });

    test('RouteResolver resolves /notifications to role-safe shell tabs', () {
      final docTarget = NotificationRouteResolver.resolve(
        currentRole: 'doctor',
        notifType: 'general',
        rawActionRoute: '/notifications',
      );
      expect(docTarget, '/doctor/notifications');

      final recTarget = NotificationRouteResolver.resolve(
        currentRole: 'receptionist',
        notifType: 'general',
        rawActionRoute: '/notifications',
      );
      expect(recTarget, '/receptionist/notifications');
    });

    test('Receptionist notifications tab preserves dedicated receptionist routes', () {
      final recTarget = NotificationRouteResolver.resolve(
        currentRole: 'receptionist',
        notifType: 'bell_call',
        rawActionRoute: '/receptionist/notifications',
      );
      expect(recTarget, '/receptionist/notifications');
    });

    test('Doctor notifications tab preserves dedicated doctor routes', () {
      final docTarget = NotificationRouteResolver.resolve(
        currentRole: 'doctor',
        notifType: 'booking_cancelled_by_patient',
        rawActionRoute: '/doctor/notifications',
      );
      expect(docTarget, '/doctor/notifications');
    });
  });

  group('Doctor & Receptionist Minimal Notification Widget Tests', () {
    testWidgets('DoctorNotificationsTab renders minimal header and empty state when no notifs',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            liveNotificationsStreamProvider.overrideWith(
              (ref) => Stream.value(<NotificationItemRx>[]),
            ),
            visitsStreamProvider.overrideWith(
              (ref) => Stream.value(<VisitRx>[]),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(body: DoctorNotificationsTab()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Notifications'), findsWidgets);
      expect(find.text('All caught up'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Unread'), findsOneWidget);
      expect(find.text('Appointments'), findsOneWidget);
      expect(find.text('Reports'), findsNothing);
    });

    testWidgets('ReceptionistNotificationsScreen renders minimal header and empty state when no notifs',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            liveNotificationsStreamProvider.overrideWith(
              (ref) => Stream.value(<NotificationItemRx>[]),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(body: ReceptionistNotificationsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Reception Alerts'), findsOneWidget);
      expect(find.text('All caught up'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Doctor Chimes'), findsOneWidget);
      expect(find.text('Bookings'), findsOneWidget);
    });

    testWidgets('DoctorNotificationsTab displays scannable notification card',
        (tester) async {
      final sampleNotif = NotificationItemRx(
        id: 'notif_doc_1',
        title: 'Appointment Cancelled: Adil Khan',
        message: 'Patient cancelled booking for today 10:30 AM',
        type: 'booking_cancelled_by_patient',
        recipientRole: 'doctor',
        recipientId: 'ramprasath',
        createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
        isRead: false,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            liveNotificationsStreamProvider.overrideWith(
              (ref) => Stream.value([sampleNotif]),
            ),
            visitsStreamProvider.overrideWith(
              (ref) => Stream.value(<VisitRx>[]),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(body: DoctorNotificationsTab()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Appointment Cancelled: Adil Khan'), findsOneWidget);
      expect(find.text('Patient cancelled booking for today 10:30 AM'), findsOneWidget);
      expect(find.text('1 new'), findsOneWidget);
      expect(find.text('Mark all read'), findsOneWidget);
    });
  });
}
