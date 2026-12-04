import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/models/notification_item_rx.dart';
import 'package:ilarclinic/core/models/patient_notification_preferences.dart';
import 'package:ilarclinic/core/routing/notification_route_resolver.dart';

void main() {
  group('Clinic Role-Based Notification Architecture Tests', () {
    test('Patient notification serialization and role binding', () {
      final now = DateTime.now();
      final notif = NotificationItemRx(
        id: 'notif_book_101',
        recipientRole: 'patient',
        recipientId: '+919876543210',
        title: 'Appointment Confirmed! 🟢',
        message: 'Your appointment with Dr. Ramprasath has been confirmed.',
        type: 'booking_confirmed',
        actionRoute: '/appointments/101',
        priority: NotificationPriority.high,
        createdAt: now,
      );

      final json = notif.toJson();
      expect(json['recipientRole'], 'patient');
      expect(json['recipientId'], '+919876543210');
      expect(json['priority'], 'high');

      final parsed = NotificationItemRx.fromJson(json);
      expect(parsed.id, 'notif_book_101');
      expect(parsed.recipientRole, 'patient');
      expect(parsed.recipientId, '+919876543210');
      expect(parsed.priority, NotificationPriority.high);
    });

    test('Doctor notification serialization with doctorId recipient', () {
      final now = DateTime.now();
      final notif = NotificationItemRx(
        id: 'notif_walkin_001',
        recipientRole: 'doctor',
        recipientId: 'ramprasath',
        title: 'New Walk-In Patient (Token #1)',
        message: 'John Doe has been registered as a walk-in.',
        type: 'walk_in_added',
        actionRoute: '/doctor/appointments',
        priority: NotificationPriority.normal,
        createdAt: now,
      );

      final json = notif.toJson();
      expect(json['recipientRole'], 'doctor');
      expect(json['recipientId'], 'ramprasath');

      final parsed = NotificationItemRx.fromJson(json);
      expect(parsed.recipientId, 'ramprasath');
      expect(parsed.type, 'walk_in_added');
    });

    test('Receptionist notification serialization with critical bell call', () {
      final now = DateTime.now();
      final notif = NotificationItemRx(
        id: 'notif_bell_ram',
        recipientRole: 'receptionist',
        recipientId: 'receptionist',
        title: 'Call Bell 🔔 — Dr. Ramprasath',
        message: 'Dr. Ramprasath is calling. Please attend the consultation room.',
        type: 'bell_call',
        priority: NotificationPriority.critical,
        createdAt: now,
      );

      final json = notif.toJson();
      expect(json['recipientRole'], 'receptionist');
      expect(json['recipientId'], 'receptionist');
      expect(json['priority'], 'critical');

      final parsed = NotificationItemRx.fromJson(json);
      expect(parsed.priority, NotificationPriority.critical);
      expect(parsed.type, 'bell_call');
    });

    test('All Staff broadcast notification serialization', () {
      final now = DateTime.now();
      final notif = NotificationItemRx(
        id: 'notif_rep_001',
        recipientRole: 'all_staff',
        recipientId: 'all_staff',
        title: 'Report Uploaded 📄',
        message: 'Patient uploaded Blood Test.pdf.',
        type: 'report_uploaded',
        priority: NotificationPriority.normal,
        createdAt: now,
      );

      final json = notif.toJson();
      expect(json['recipientRole'], 'all_staff');
      expect(json['recipientId'], 'all_staff');

      final parsed = NotificationItemRx.fromJson(json);
      expect(parsed.recipientRole, 'all_staff');
    });

    test('PatientNotificationPreferences defaults and serialization', () {
      final def = PatientNotificationPreferences.defaults();
      expect(def.appointmentReminders, isTrue);
      expect(def.prescriptionAlerts, isTrue);
      expect(def.clinicAnnouncements, isFalse);

      final json = def.toJson();
      expect(json['appointmentReminders'], isTrue);
      expect(json['prescriptionAlerts'], isTrue);
      expect(json['clinicAnnouncements'], isFalse);

      final parsed = PatientNotificationPreferences.fromJson(json);
      expect(parsed.appointmentReminders, isTrue);
      expect(parsed.prescriptionAlerts, isTrue);

      final toggled = def.copyWith(appointmentReminders: false);
      expect(toggled.appointmentReminders, isFalse);
      expect(toggled.prescriptionAlerts, isTrue);
    });

    test('Appointment Reminder offsets (24h, 12h, 3h, 30m) calculate accurately', () {
      final aptTime = DateTime(2026, 12, 1, 10, 0); // 10:00 AM

      final t24 = aptTime.subtract(const Duration(hours: 24));
      final t12 = aptTime.subtract(const Duration(hours: 12));
      final t3 = aptTime.subtract(const Duration(hours: 3));
      final t30 = aptTime.subtract(const Duration(minutes: 30));

      expect(t24, DateTime(2026, 11, 30, 10, 0));
      expect(t12, DateTime(2026, 11, 30, 22, 0));
      expect(t3, DateTime(2026, 12, 1, 7, 0));
      expect(t30, DateTime(2026, 12, 1, 9, 30));
    });

    test('NotificationRouteResolver enforces strict role boundaries', () {
      // 1. Receptionist clicking doctor route MUST be contained in receptionist workspace
      final recepReportRoute = NotificationRouteResolver.resolve(
        currentRole: 'receptionist',
        notifType: 'report_uploaded',
        rawActionRoute: '/doctor/patients',
      );
      expect(recepReportRoute, '/receptionist/queue');

      final recepBillRoute = NotificationRouteResolver.resolve(
        currentRole: 'receptionist',
        notifType: 'bill_created',
        rawActionRoute: '/doctor/patients',
      );
      expect(recepBillRoute, '/receptionist/billing');

      final recepBookingRoute = NotificationRouteResolver.resolve(
        currentRole: 'receptionist',
        notifType: 'booking_request',
        rawActionRoute: '/doctor/appointments',
      );
      expect(recepBookingRoute, '/receptionist/queue');

      // 2. Patient clicking staff route MUST be contained in patient workspace
      final ptDoctorRoute = NotificationRouteResolver.resolve(
        currentRole: 'patient',
        notifType: 'rx_issued',
        rawActionRoute: '/doctor/appointments',
      );
      expect(ptDoctorRoute, '/records');

      final ptRecepRoute = NotificationRouteResolver.resolve(
        currentRole: 'patient',
        notifType: 'booking_confirmed',
        rawActionRoute: '/receptionist/queue',
        data: {'appointmentId': '101'},
      );
      expect(ptRecepRoute, '/appointments/101');

      // 3. Doctor clicking staff/patient route maps to doctor workspace
      final docQueueRoute = NotificationRouteResolver.resolve(
        currentRole: 'doctor',
        notifType: 'booking_request',
        rawActionRoute: '/receptionist/queue',
      );
      expect(docQueueRoute, '/doctor/appointments');
    });
  });
}
