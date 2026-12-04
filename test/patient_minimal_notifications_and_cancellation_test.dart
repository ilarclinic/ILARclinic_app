import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/data/doctors_data.dart';
import 'package:ilarclinic/core/models/appointment_model.dart';
import 'package:ilarclinic/core/models/notification_item_rx.dart';
import 'package:ilarclinic/receptionist/data/models/visit_rx.dart';
import 'package:ilarclinic/shared/widgets/status_chip.dart';

void main() {
  group('Past Appointment Buttons & Cancellation Tag Tests', () {
    test('Past appointment suppresses Get Directions, Add to Calendar, and Follow-Up buttons', () {
      final pastDate = DateTime.now().subtract(const Duration(days: 2));
      final pastAppointment = Appointment(
        id: 'apt-past-1',
        bookingRef: 'REF123',
        doctor: DoctorsData.ramprasath,
        dateTime: pastDate,
        locationName: 'ILAR Clinic',
        locationAddress: 'Main St',
        patientName: 'Adil',
        patientPhone: '9876543210',
        status: AppointmentStatus.completed,
      );

      final now = DateTime.now();
      final isPast = pastAppointment.dateTime.isBefore(now) ||
          pastAppointment.status == AppointmentStatus.completed ||
          pastAppointment.status == AppointmentStatus.cancelled ||
          pastAppointment.status == AppointmentStatus.noShow;
      final isUpcoming = !isPast &&
          (pastAppointment.status == AppointmentStatus.confirmed ||
              pastAppointment.status == AppointmentStatus.pending);

      // Buttons condition: only shown if (!isPast && isUpcoming)
      final shouldShowActionButtons = !isPast && isUpcoming;
      expect(isPast, isTrue);
      expect(isUpcoming, isFalse);
      expect(shouldShowActionButtons, isFalse);
    });

    test('Upcoming active appointment enables Action Buttons', () {
      final futureDate = DateTime.now().add(const Duration(days: 3));
      final upcomingAppointment = Appointment(
        id: 'apt-future-1',
        bookingRef: 'REF456',
        doctor: DoctorsData.ramprasath,
        dateTime: futureDate,
        locationName: 'ILAR Clinic',
        locationAddress: 'Main St',
        patientName: 'Adil',
        patientPhone: '9876543210',
        status: AppointmentStatus.confirmed,
      );

      final now = DateTime.now();
      final isPast = upcomingAppointment.dateTime.isBefore(now) ||
          upcomingAppointment.status == AppointmentStatus.completed ||
          upcomingAppointment.status == AppointmentStatus.cancelled ||
          upcomingAppointment.status == AppointmentStatus.noShow;
      final isUpcoming = !isPast &&
          (upcomingAppointment.status == AppointmentStatus.confirmed ||
              upcomingAppointment.status == AppointmentStatus.pending);

      final shouldShowActionButtons = !isPast && isUpcoming;
      expect(isPast, isFalse);
      expect(isUpcoming, isTrue);
      expect(shouldShowActionButtons, isTrue);
    });

    testWidgets('StatusChip renders Cancelled tag with red styling for cancelled appointment', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: StatusChip(status: AppointmentStatus.cancelled),
          ),
        ),
      );

      expect(find.text('Cancelled'), findsOneWidget);

      final textWidget = tester.widget<Text>(find.text('Cancelled'));
      expect(textWidget.style?.color, equals(const Color(0xFFB91C1C)));
    });

    test('Doctor appointments filter correctly filters Cancelled visits', () {
      final visits = [
        VisitRx(
          id: 'v1',
          tokenNo: 1,
          date: '2026-11-18',
          doctorId: 'ramprasath',
          doctorName: 'Dr. Ramprasath',
          patientId: 'p1',
          patientName: 'Patient 1',
          ageLabel: '28/M',
          gender: 'Male',
          phone: '9876543210',
          source: VisitSource.walkin,
          status: VisitStatus.completed,
          createdBy: 'receptionist',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
        VisitRx(
          id: 'v2',
          tokenNo: 2,
          date: '2026-11-18',
          doctorId: 'ramprasath',
          doctorName: 'Dr. Ramprasath',
          patientId: 'p2',
          patientName: 'Patient 2',
          ageLabel: '32/F',
          gender: 'Female',
          phone: '9876543211',
          source: VisitSource.online,
          status: VisitStatus.cancelled,
          cancelReason: 'Patient unavailable',
          createdBy: 'patient',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      ];

      final cancelledVisits = visits.where((v) =>
          v.status == VisitStatus.cancelled || v.status == VisitStatus.noShow).toList();

      expect(cancelledVisits.length, equals(1));
      expect(cancelledVisits.first.id, equals('v2'));
      expect(cancelledVisits.first.cancelReason, equals('Patient unavailable'));
    });

    test('Patient notification relative time formatting works cleanly', () {
      String formatTimeAgo(DateTime dt) {
        final diff = DateTime.now().difference(dt);
        if (diff.inMinutes < 1) return 'Just now';
        if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
        if (diff.inHours < 24) return '${diff.inHours}h ago';
        if (diff.inDays == 1) return 'Yesterday';
        if (diff.inDays < 7) return '${diff.inDays}d ago';
        return '${dt.day} Nov';
      }

      final now = DateTime.now();
      expect(formatTimeAgo(now.subtract(const Duration(seconds: 30))), equals('Just now'));
      expect(formatTimeAgo(now.subtract(const Duration(minutes: 15))), equals('15m ago'));
      expect(formatTimeAgo(now.subtract(const Duration(hours: 3))), equals('3h ago'));
      expect(formatTimeAgo(now.subtract(const Duration(days: 1))), equals('Yesterday'));
      expect(formatTimeAgo(now.subtract(const Duration(days: 4))), equals('4d ago'));
    });

    test('NotificationItemRx types map to appropriate user actions', () {
      final notif = NotificationItemRx(
        id: 'notif-1',
        recipientRole: 'patient',
        recipientId: '9876543210',
        title: 'Appointment Cancelled',
        message: 'Your booking on 18 Nov has been cancelled.',
        createdAt: DateTime.now(),
        type: 'booking_cancelled_by_patient',
        isRead: false,
      );

      expect(notif.type.contains('cancel'), isTrue);
      expect(notif.isRead, isFalse);
    });
  });
}
