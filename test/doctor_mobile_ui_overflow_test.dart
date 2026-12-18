import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/doctor/providers/doctor_providers.dart';
import 'package:ilarclinic/doctor/ui/appointments/appointments_screen.dart';
import 'package:ilarclinic/doctor/ui/billing/doctor_billing_screen.dart';
import 'package:ilarclinic/doctor/ui/insights/insights_screen.dart';
import 'package:ilarclinic/doctor/ui/patients/patients_screen.dart';
import 'package:ilarclinic/doctor/ui/pharmacy/pharmacy_screen.dart';
import 'package:ilarclinic/doctor/ui/profile/doctor_profile_screen.dart';
import 'package:ilarclinic/receptionist/data/models/bill_rx.dart';
import 'package:ilarclinic/receptionist/data/models/patient_rx.dart';
import 'package:ilarclinic/receptionist/providers/receptionist_providers.dart';

void main() {
  final samplePatient = PatientRx(
    id: 'pat_m1',
    name: 'Adil Mobile Test',
    phone: '+919898989898',
    ageValue: 32,
    ageUnit: AgeUnit.years,
    ageRecordedOn: DateTime(2026, 12, 1),
    gender: Gender.male,
    createdAt: DateTime(2026, 12, 1),
    createdBy: 'reception',
  );

  List<Override> baseOverrides() => [
        visitsStreamProvider.overrideWith((_) => Stream.value(const [])),
        patientsStreamProvider
            .overrideWith((_) => Stream.value([samplePatient])),
        prescriptionsStreamProvider.overrideWith((_) => Stream.value(const [])),
        surgeriesStreamProvider.overrideWith((_) => Stream.value(const [])),
        billsStreamProvider.overrideWith((_) => Stream.value(<BillRx>[])),
        activeBellCallStreamProvider.overrideWith((_) => Stream.value(null)),
      ];

  testWidgets('DoctorPatientsScreen puts 3 buttons in 1 row & zero overflow at 360x780',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: baseOverrides(),
        child: const MaterialApp(home: Scaffold(body: DoctorPatientsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    final newRxTop = tester.getTopLeft(find.text('New Rx')).dy;
    final oldRxTop = tester.getTopLeft(find.text('Old Rx')).dy;
    final billingTop = tester.getTopLeft(find.text('Billing')).dy;
    expect((newRxTop - oldRxTop).abs(), lessThan(2.0));
    expect((oldRxTop - billingTop).abs(), lessThan(2.0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('DoctorAppointmentsScreen has zero overflow at 360x780',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: baseOverrides(),
        child: const MaterialApp(
          home: Scaffold(body: DoctorAppointmentsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('InsightsScreen has zero overflow at 360x780', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: baseOverrides(),
        child: const MaterialApp(home: Scaffold(body: InsightsScreen())),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('DoctorBillingScreen has zero overflow at 360x780',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: baseOverrides(),
        child: const MaterialApp(home: Scaffold(body: DoctorBillingScreen())),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('PharmacyScreen has zero overflow at 360x780', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: baseOverrides(),
        child: const MaterialApp(home: Scaffold(body: PharmacyScreen())),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('DoctorProfileScreen has zero overflow at 360x780',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: baseOverrides(),
        child: const MaterialApp(home: Scaffold(body: DoctorProfileScreen())),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
