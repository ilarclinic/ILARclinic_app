import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/data/doctors_data.dart';
import 'package:ilarclinic/core/models/appointment_model.dart';
import 'package:ilarclinic/core/providers/appointments_provider.dart';
import 'package:ilarclinic/core/providers/session_provider.dart';
import 'package:ilarclinic/doctor/data/models/prescription_rx.dart';
import 'package:ilarclinic/doctor/providers/doctor_providers.dart';
import 'package:ilarclinic/doctor/providers/patient_bills_provider.dart';
import 'package:ilarclinic/doctor/ui/patients/patient_detail_screen.dart';
import 'package:ilarclinic/features/profile/ui/profile_screen.dart';
import 'package:ilarclinic/receptionist/data/models/patient_rx.dart';
import 'package:ilarclinic/receptionist/providers/receptionist_providers.dart';

void main() {
  testWidgets(
      'ProfileScreen removes 3-container quick row and adds Cancelled Bookings under Clinic & Care',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final cancelledApt = Appointment(
      id: 'apt_cancel_1',
      bookingRef: 'ILAR-C1',
      doctor: DoctorsData.ramprasath,
      dateTime: DateTime(2026, 12, 16, 10, 30),
      locationName: 'ILAR Clinic - Anna Nagar',
      locationAddress: 'Chennai',
      status: AppointmentStatus.cancelled,
      cancelReason: 'Doctor on leave',
      patientName: 'Adil',
      patientPhone: '+919898989898',
    );

    final aptNotifier = AppointmentsNotifier()..state = [cancelledApt];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialSessionProvider.overrideWithValue(
            const SessionState(
              role: UserRole.patient,
              phone: '+919898989898',
            ),
          ),
          appointmentsProvider.overrideWith((_) => aptNotifier),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // The 3-container quick row ('Appointments' & 'Support' shortcut tiles) is removed.
    expect(find.text('Appointments'), findsNothing);
    expect(find.text('Support'), findsNothing);

    // Cancelled Bookings appears under Clinic & Care.
    expect(find.text('Cancelled Bookings'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Cancelled Bookings'), 200);
    await tester.tap(find.text('Cancelled Bookings'));
    await tester.pumpAndSettle();

    expect(find.text('Cancelled Bookings (1)'), findsOneWidget);
    expect(find.textContaining('Doctor on leave'), findsOneWidget);
  });

  testWidgets(
      'DoctorPatientDetailScreen renders Print button and has no mobile overflow at 360x780',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final patient = PatientRx(
      id: 'pat_1',
      name: 'Adil Patient',
      phone: '+919898989898',
      ageValue: 30,
      ageUnit: AgeUnit.years,
      ageRecordedOn: DateTime(2026, 12, 1),
      gender: Gender.male,
      createdAt: DateTime(2026, 12, 1),
      createdBy: 'reception',
    );

    final rx = PrescriptionRx(
      id: 'rx_1',
      visitId: 'visit_1',
      patientId: 'pat_1',
      patientName: 'Adil Patient',
      patientPhone: '+919898989898',
      patientGender: 'Male',
      doctorId: 'ramprasath',
      doctorName: 'Dr. D. R. Ramprasath',
      doctorSpecialty: 'Orthopaedics',
      doctorRegNo: 'TNMC-12345',
      date: '2026-12-15',
      chiefComplaints: 'Knee pain',
      diagnosis: 'Mild osteoarthritis',
      status: PrescriptionStatus.sent,
      sentAt: DateTime(2026, 12, 15, 11, 0),
      createdAt: DateTime(2026, 12, 15, 10, 0),
      updatedAt: DateTime(2026, 12, 15, 11, 0),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          patientsStreamProvider.overrideWith((_) => Stream.value([patient])),
          prescriptionsStreamProvider.overrideWith((_) => Stream.value([rx])),
          patientBillsProvider.overrideWith((ref, patientId) => const []),
        ],
        child: const MaterialApp(
          home: DoctorPatientDetailScreen(patientId: 'pat_1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Print'), findsOneWidget);
    expect(find.text('Share PDF'), findsOneWidget);
    expect(find.text('View'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
