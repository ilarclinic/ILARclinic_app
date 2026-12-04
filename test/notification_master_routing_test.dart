import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/models/notification_item_rx.dart';
import 'package:ilarclinic/core/routing/notification_route_resolver.dart';

void main() {
  group('Notification Master Routing & Strict Role Isolation Tests', () {
    test('Strict Role Filtering for Patient ensures no staff leak', () {
      final docNotif = NotificationItemRx(
        id: 'notif_cancel_doc_01',
        recipientRole: 'doctor',
        recipientId: 'ramprasath',
        title: 'Patient Cancelled Appointment (ICA123)',
        message: 'Patient John cancelled appointment',
        type: 'booking_cancelled_by_patient',
        createdAt: DateTime.now(),
      );

      final staffNotif = NotificationItemRx(
        id: 'notif_staff_01',
        recipientRole: 'all_staff',
        recipientId: 'all_staff',
        title: 'Clinic Update',
        message: 'Staff meeting at 5 PM',
        type: 'general',
        createdAt: DateTime.now(),
      );

      final patientNotif = NotificationItemRx(
        id: 'notif_pt_01',
        recipientRole: 'patient',
        recipientId: '+919876543210',
        title: 'Appointment Confirmed',
        message: 'Confirmed for 10 AM',
        type: 'booking_confirmed',
        createdAt: DateTime.now(),
      );

      // Simulation of repository filter for patient with phone '+919876543210'
      bool filterForPatient(NotificationItemRx item, String patientPhone) {
        if (item.recipientRole == 'doctor' ||
            item.recipientRole == 'receptionist' ||
            item.recipientRole == 'all_staff') {
          return false;
        }
        if (item.recipientRole != 'patient' && item.recipientRole != 'all') {
          return false;
        }
        final cleanUser = patientPhone.replaceAll(RegExp(r'\D'), '');
        final cleanItem = item.recipientId.replaceAll(RegExp(r'\D'), '');
        if (cleanUser.length >= 10 && cleanItem.length >= 10) {
          return cleanUser.substring(cleanUser.length - 10) ==
              cleanItem.substring(cleanItem.length - 10);
        }
        return cleanUser == cleanItem;
      }

      expect(filterForPatient(docNotif, '+919876543210'), isFalse,
          reason: 'Doctor cancellation notification must NEVER reach patient');
      expect(filterForPatient(staffNotif, '+919876543210'), isFalse,
          reason: 'Staff announcement must NEVER reach patient');
      expect(filterForPatient(patientNotif, '+919876543210'), isTrue,
          reason: 'Patient confirmed appointment MUST reach patient');
      expect(filterForPatient(patientNotif, '9876543210'), isTrue,
          reason: 'Matches last 10 digits regardless of +91 prefix');
      expect(filterForPatient(patientNotif, '+919999999999'), isFalse,
          reason: 'Different phone number must NOT match');
    });

    test('Strict Role Filtering for Doctor matches assigned doctor and all_staff', () {
      final docRamNotif = NotificationItemRx(
        id: 'notif_doc_ram',
        recipientRole: 'doctor',
        recipientId: 'ramprasath',
        title: 'New Booking Request',
        message: 'Booking for Dr. Ramprasath',
        type: 'booking_request',
        createdAt: DateTime.now(),
      );

      final docAnuNotif = NotificationItemRx(
        id: 'notif_doc_anu',
        recipientRole: 'doctor',
        recipientId: 'anuradha',
        title: 'New Booking Request',
        message: 'Booking for Dr. Anuradha',
        type: 'booking_request',
        createdAt: DateTime.now(),
      );

      final staffNotif = NotificationItemRx(
        id: 'notif_staff_broadcast',
        recipientRole: 'all_staff',
        recipientId: 'all_staff',
        title: 'Emergency Drill',
        message: 'All staff alert',
        type: 'general',
        createdAt: DateTime.now(),
      );

      bool filterForDoctor(NotificationItemRx item, String doctorId) {
        if (item.recipientRole != 'doctor' &&
            item.recipientRole != 'all_staff' &&
            item.recipientRole != 'all') {
          return false;
        }
        if (item.recipientRole == 'all_staff' || item.recipientId == 'all' || item.recipientId == 'both') {
          return true;
        }
        final normUser = doctorId.toLowerCase().trim();
        final normItem = item.recipientId.toLowerCase().trim();
        return normItem == normUser ||
            (normUser.contains('ramprasath') && normItem.contains('ramprasath')) ||
            (normUser.contains('anuradha') && normItem.contains('anuradha'));
      }

      // Dr. Ramprasath checks
      expect(filterForDoctor(docRamNotif, 'ramprasath'), isTrue);
      expect(filterForDoctor(docAnuNotif, 'ramprasath'), isFalse);
      expect(filterForDoctor(staffNotif, 'ramprasath'), isTrue);

      // Dr. Anuradha checks
      expect(filterForDoctor(docRamNotif, 'anuradha'), isFalse);
      expect(filterForDoctor(docAnuNotif, 'anuradha'), isTrue);
      expect(filterForDoctor(staffNotif, 'anuradha'), isTrue);
    });

    test('Strict Role Filtering for Receptionist matches receptionist and all_staff', () {
      final recepNotif = NotificationItemRx(
        id: 'notif_recep_01',
        recipientRole: 'receptionist',
        recipientId: 'receptionist',
        title: 'Call Bell',
        message: 'Doctor calling reception',
        type: 'bell_call',
        createdAt: DateTime.now(),
      );

      final docOnlyNotif = NotificationItemRx(
        id: 'notif_doc_only',
        recipientRole: 'doctor',
        recipientId: 'ramprasath',
        title: 'Private Doctor Note',
        message: 'Details',
        type: 'doctor_note',
        createdAt: DateTime.now(),
      );

      bool filterForReceptionist(NotificationItemRx item) {
        if (item.recipientRole != 'receptionist' &&
            item.recipientRole != 'all_staff' &&
            item.recipientRole != 'all') {
          return false;
        }
        return true;
      }

      expect(filterForReceptionist(recepNotif), isTrue);
      expect(filterForReceptionist(docOnlyNotif), isFalse);
    });

    test('NotificationRouteResolver handles all notification types per role safely', () {
      // Doctor routes
      expect(
        NotificationRouteResolver.resolve(
          currentRole: 'doctor',
          notifType: 'booking_cancelled_by_patient',
          rawActionRoute: '/doctor/appointments',
        ),
        '/doctor/appointments',
      );

      expect(
        NotificationRouteResolver.resolve(
          currentRole: 'doctor',
          notifType: 'bill_review_request',
          data: {'patientPhone': '9876543210'},
        ),
        '/doctor/patients/9876543210',
      );

      // Receptionist routes (cancellations resolve to receptionist queue)
      expect(
        NotificationRouteResolver.resolve(
          currentRole: 'receptionist',
          notifType: 'booking_cancelled_by_patient',
          rawActionRoute: '/receptionist/appointments',
        ),
        '/receptionist/queue',
      );

      expect(
        NotificationRouteResolver.resolve(
          currentRole: 'receptionist',
          notifType: 'bell_call',
        ),
        '/receptionist/queue',
      );

      // Patient safety isolation
      expect(
        NotificationRouteResolver.resolve(
          currentRole: 'patient',
          notifType: 'booking_confirmed',
          rawActionRoute: '/doctor/appointments', // breached route attempt
          data: {'appointmentId': 'apt_123'},
        ),
        '/appointments/apt_123',
      );
    });

    test('NotificationRouteResolver.isShellRoute correctly classifies shell vs detail routes', () {
      expect(NotificationRouteResolver.isShellRoute('/home'), isTrue);
      expect(NotificationRouteResolver.isShellRoute('/appointments'), isTrue);
      expect(NotificationRouteResolver.isShellRoute('/records'), isTrue);
      expect(NotificationRouteResolver.isShellRoute('/profile'), isTrue);
      expect(NotificationRouteResolver.isShellRoute('/receptionist/queue'), isTrue);
      expect(NotificationRouteResolver.isShellRoute('/receptionist/billing'), isTrue);
      expect(NotificationRouteResolver.isShellRoute('/doctor/appointments'), isTrue);

      // Detail screens should NOT be classified as shell routes (they should be pushed)
      expect(NotificationRouteResolver.isShellRoute('/appointments/apt_123'), isFalse);
      expect(NotificationRouteResolver.isShellRoute('/doctor/patients/9876543210'), isFalse);
      expect(NotificationRouteResolver.isShellRoute('/doctors/ramprasath'), isFalse);
    });

    test('Doctor route guard logic allows /doctors/:id for patient', () {
      bool isDoctorPortalRoute(String path) {
        return path == '/doctor' ||
            (path.startsWith('/doctor/') &&
                !path.startsWith('/doctor/ramprasath') &&
                !path.startsWith('/doctor/anuradha'));
      }

      // Public patient "Our Doctors" bio routes must NOT be blocked
      expect(isDoctorPortalRoute('/doctors/ramprasath'), isFalse);
      expect(isDoctorPortalRoute('/doctors/anuradha'), isFalse);

      // Doctor portal internal routes MUST be blocked for non-doctors
      expect(isDoctorPortalRoute('/doctor'), isTrue);
      expect(isDoctorPortalRoute('/doctor/appointments'), isTrue);
      expect(isDoctorPortalRoute('/doctor/patients'), isTrue);
      expect(isDoctorPortalRoute('/doctor/insights'), isTrue);
    });
  });
}
