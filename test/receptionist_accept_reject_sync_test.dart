import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/services/booking_decision_helper.dart';
import 'package:ilarclinic/receptionist/data/models/clinic_config_rx.dart';
import 'package:ilarclinic/receptionist/data/models/visit_rx.dart';
import 'package:ilarclinic/receptionist/data/repositories/visits_repository.dart';
import 'package:ilarclinic/receptionist/providers/receptionist_providers.dart';
import 'package:ilarclinic/receptionist/ui/queue/queue_screen.dart';

void main() {
  test('BookingDecisionHelper.resolveAppointmentId resolves visit_ prefix', () {
    expect(
      BookingDecisionHelper.resolveAppointmentId(
        visitId: 'visit_apt_123',
        appointmentId: null,
      ),
      'apt_123',
    );
    expect(
      BookingDecisionHelper.resolveAppointmentId(
        visitId: 'visit_apt_123',
        appointmentId: 'explicit_456',
      ),
      'explicit_456',
    );
    expect(
      BookingDecisionHelper.resolveAppointmentId(
        visitId: 'raw_789',
      ),
      'raw_789',
    );
  });

  testWidgets(
      'QueueScreen shows Accept and Reject buttons on booked visit without overflow at 360x780',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final todayStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final bookedVisit = VisitRx(
      id: 'visit_apt_1',
      patientId: 'pat_1',
      patientName: 'Test Patient',
      phone: '+919876543210',
      ageLabel: '29 yrs',
      gender: 'Female',
      doctorId: 'anuradha',
      doctorName: 'L. V. Anuradha',
      date: todayStr,
      source: VisitSource.online,
      appointmentId: 'apt_1',
      slotStart: now,
      tokenNo: 1,
      status: VisitStatus.booked,
      createdBy: 'patient_app',
      createdAt: now,
      updatedAt: now,
    );

    final repo = InMemoryVisitsRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          visitsRepositoryProvider.overrideWithValue(repo),
          visitsStreamProvider.overrideWith((ref) => Stream.value([bookedVisit])),
          clinicConfigStreamProvider
              .overrideWith((ref) => Stream.value(const ClinicConfig())),
        ],
        child: const MaterialApp(
          home: Scaffold(body: QueueScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Test Patient'), findsOneWidget);
    expect(find.text('Accept'), findsOneWidget);
    expect(find.text('Reject'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
