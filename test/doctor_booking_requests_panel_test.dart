import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/models/notification_item_rx.dart';
import 'package:ilarclinic/core/providers/live_notifications_provider.dart';
import 'package:ilarclinic/doctor/ui/notifications/doctor_booking_requests_panel.dart';
import 'package:ilarclinic/doctor/ui/notifications/doctor_notifications_tab.dart';
import 'package:ilarclinic/receptionist/data/models/visit_rx.dart';
import 'package:ilarclinic/receptionist/providers/receptionist_providers.dart';

void main() {
  group('filterDoctorBookingRequests Logic Tests', () {
    final baseNow = DateTime(2026, 12, 4, 10, 0);

    VisitRx makeVisit({
      required String id,
      required String doctorId,
      required String date,
      required DateTime slotStart,
      VisitSource source = VisitSource.online,
      VisitStatus status = VisitStatus.booked,
    }) {
      return VisitRx(
        id: id,
        patientId: 'p_$id',
        patientName: 'Patient $id',
        phone: '+919876543210',
        ageLabel: '28 yrs',
        gender: 'Male',
        doctorId: doctorId,
        doctorName: doctorId == 'anuradha'
            ? 'Dr. L. V. Anuradha'
            : 'Dr. D. R. Ramprasath',
        date: date,
        source: source,
        slotStart: slotStart,
        tokenNo: 0,
        status: status,
        createdBy: 'patient_app',
        createdAt: baseNow,
        updatedAt: baseNow,
      );
    }

    final sampleVisits = [
      // Past date (should be excluded)
      makeVisit(
        id: 'past',
        doctorId: 'ramprasath',
        date: '2026-12-03',
        slotStart: DateTime(2026, 12, 3, 18, 0),
      ),
      // Today pending (Ramprasath)
      makeVisit(
        id: 'today',
        doctorId: 'ramprasath',
        date: '2026-12-04',
        slotStart: DateTime(2026, 12, 4, 18, 30),
      ),
      // Tomorrow pending (Ramprasath)
      makeVisit(
        id: 'tomorrow',
        doctorId: 'ramprasath',
        date: '2026-12-05',
        slotStart: DateTime(2026, 12, 5, 19, 0),
      ),
      // Future custom date pending (Ramprasath)
      makeVisit(
        id: 'future',
        doctorId: 'ramprasath',
        date: '2026-12-10',
        slotStart: DateTime(2026, 12, 10, 18, 0),
      ),
      // Already confirmed / waiting (should be excluded)
      makeVisit(
        id: 'confirmed',
        doctorId: 'ramprasath',
        date: '2026-12-05',
        slotStart: DateTime(2026, 12, 5, 18, 0),
        status: VisitStatus.waiting,
      ),
      // Other doctor (Anuradha)
      makeVisit(
        id: 'other_doc',
        doctorId: 'anuradha',
        date: '2026-12-05',
        slotStart: DateTime(2026, 12, 5, 10, 30),
      ),
    ];

    test('Returns only future pending online requests for target doctor', () {
      final res = filterDoctorBookingRequests(
        visits: sampleVisits,
        doctorId: 'ramprasath',
        filter: BookingDateFilter.all,
        nowOverride: baseNow,
      );

      expect(res.map((v) => v.id).toList(), ['today', 'tomorrow', 'future']);
    });

    test('Date filters isolate Today, Tomorrow, and Custom Date accurately', () {
      final todayRes = filterDoctorBookingRequests(
        visits: sampleVisits,
        doctorId: 'ramprasath',
        filter: BookingDateFilter.today,
        nowOverride: baseNow,
      );
      expect(todayRes.map((v) => v.id).toList(), ['today']);

      final tomorrowRes = filterDoctorBookingRequests(
        visits: sampleVisits,
        doctorId: 'ramprasath',
        filter: BookingDateFilter.tomorrow,
        nowOverride: baseNow,
      );
      expect(tomorrowRes.map((v) => v.id).toList(), ['tomorrow']);

      final customRes = filterDoctorBookingRequests(
        visits: sampleVisits,
        doctorId: 'ramprasath',
        filter: BookingDateFilter.custom,
        customDate: DateTime(2026, 12, 10),
        nowOverride: baseNow,
      );
      expect(customRes.map((v) => v.id).toList(), ['future']);
    });
  });

  group('DoctorNotificationsTab Split Desktop Layout Widget Tests', () {
    testWidgets(
        'Desktop view shows Notifications on left and Booking Requests on right',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now();
      final tomorrow = DateTime(now.year, now.month, now.day + 1, 18, 30);
      final tomorrowYmd =
          '${tomorrow.year}-${tomorrow.month.toString().padLeft(2, '0')}-${tomorrow.day.toString().padLeft(2, '0')}';

      final sampleVisits = [
        VisitRx(
          id: 'visit_req_1',
          patientId: 'p1',
          patientName: 'Karthik Raja',
          phone: '+919876543210',
          ageLabel: '35 yrs',
          gender: 'Male',
          doctorId: 'ramprasath',
          doctorName: 'Dr. D. R. Ramprasath',
          date: tomorrowYmd,
          source: VisitSource.online,
          appointmentId: 'req_1',
          slotStart: tomorrow,
          tokenNo: 0,
          status: VisitStatus.booked,
          reason: 'Knee stiffness review',
          createdBy: 'patient_app',
          createdAt: now,
          updatedAt: now,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            liveNotificationsStreamProvider.overrideWith(
              (ref) => Stream.value(<NotificationItemRx>[]),
            ),
            visitsStreamProvider.overrideWith(
              (ref) => Stream.value(sampleVisits),
            ),
          ],
          child: const MaterialApp(
            home: DoctorNotificationsTab(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Left panel header
      expect(find.text('Notifications'), findsOneWidget);
      // Right panel header & date filters
      expect(find.text('Booking Requests'), findsOneWidget);
      expect(find.text('All Dates'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Tomorrow'), findsOneWidget);

      // Minimal card content & Accept/Reject buttons
      expect(find.text('Karthik Raja'), findsOneWidget);
      expect(find.text('Knee stiffness review'), findsOneWidget);
      expect(find.text('Accept'), findsOneWidget);
      expect(find.text('Reject'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
