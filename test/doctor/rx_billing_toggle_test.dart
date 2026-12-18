import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ilarclinic/doctor/data/models/prescription_rx.dart';
import 'package:ilarclinic/doctor/data/repositories/prescriptions_repository.dart';
import 'package:ilarclinic/doctor/providers/doctor_providers.dart';
import 'package:ilarclinic/doctor/ui/consultation/consultation_screen.dart';
import 'package:ilarclinic/receptionist/data/models/visit_rx.dart';
import 'package:ilarclinic/receptionist/data/repositories/bills_repository.dart';
import 'package:ilarclinic/receptionist/data/repositories/visits_repository.dart';
import 'package:ilarclinic/receptionist/providers/receptionist_providers.dart';

void main() {
  VisitRx buildSampleVisit() {
    final now = DateTime(2026, 12, 4, 18, 0);
    return VisitRx(
      id: 'visit_rx_toggle_1',
      patientId: 'pat_toggle_1',
      patientName: 'Meera Nair',
      phone: '+919876543211',
      ageLabel: '32 yrs',
      gender: 'Female',
      doctorId: 'anuradha',
      doctorName: 'Dr. L. V. Anuradha',
      date: '2026-12-04',
      source: VisitSource.walkin,
      slotStart: now,
      tokenNo: 4,
      status: VisitStatus.inConsultation,
      createdBy: 'receptionist',
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> pumpConsultationScreen(
    WidgetTester tester, {
    required VisitRx visit,
    required LocalPrescriptionsRepository prescriptionsRepo,
    required InMemoryBillsRepository billsRepo,
    required InMemoryVisitsRepository visitsRepo,
  }) async {
    tester.view.physicalSize = const Size(1400, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final router = GoRouter(
      initialLocation: '/consultation',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: Text('Home')),
          routes: [
            GoRoute(
              path: 'consultation',
              builder: (_, _) => DoctorConsultationScreen(visitId: visit.id),
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          prescriptionsRepositoryProvider.overrideWithValue(prescriptionsRepo),
          billsRepositoryProvider.overrideWithValue(billsRepo),
          visitsRepositoryProvider.overrideWithValue(visitsRepo),
          visitsStreamProvider.overrideWith((_) => Stream.value([visit])),
          prescriptionsStreamProvider.overrideWith(
            (_) => Stream.value(const <PrescriptionRx>[]),
          ),
          billsStreamProvider.overrideWith((_) => Stream.value(const [])),
          activeBellCallStreamProvider.overrideWith((_) => Stream.value(null)),
          medicinesStreamProvider.overrideWith((_) => Stream.value(const [])),
          medicinesCatalogueAsyncProvider.overrideWith((_) async => const []),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );

    await tester.pumpAndSettle();
  }

  group('New Rx Billing Toggle Tests', () {
    testWidgets(
      'Saving Rx with billing toggled OFF saves Rx only and creates 0 bills',
      (tester) async {
        final visit = buildSampleVisit();
        final prescriptionsRepo = LocalPrescriptionsRepository();
        final billsRepo = InMemoryBillsRepository();
        final visitsRepo = InMemoryVisitsRepository();
        await visitsRepo.upsertVisit(visit);

        await pumpConsultationScreen(
          tester,
          visit: visit,
          prescriptionsRepo: prescriptionsRepo,
          billsRepo: billsRepo,
          visitsRepo: visitsRepo,
        );

        // Default is ON with Estimated bill shown
        expect(find.text('Estimated bill '), findsOneWidget);
        final toggleFinder = find.byKey(const Key('rx_billing_toggle_switch'));
        expect(toggleFinder, findsOneWidget);

        // Turn billing OFF
        await tester.ensureVisible(toggleFinder);
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(
          find.text('Billing is disabled for this Rx — no bill will be saved.'),
          findsOneWidget,
        );
        expect(find.text('Billing: Off'), findsOneWidget);
        expect(find.text('Estimated bill '), findsNothing);

        // Save & send Rx
        await tester.tap(find.text('Save & send Rx'));
        await tester.pumpAndSettle();

        final savedRx = await prescriptionsRepo.getPrescriptions();
        final savedBills = await billsRepo.streamAll().first;

        expect(savedRx, hasLength(1));
        expect(savedRx.first.patientName, 'Meera Nair');
        expect(savedRx.first.status, PrescriptionStatus.sent);
        expect(savedBills, isEmpty);
      },
    );

    testWidgets(
      'Saving draft with billing OFF saves draft Rx and creates 0 bills',
      (tester) async {
        final visit = buildSampleVisit();
        final prescriptionsRepo = LocalPrescriptionsRepository();
        final billsRepo = InMemoryBillsRepository();
        final visitsRepo = InMemoryVisitsRepository();
        await visitsRepo.upsertVisit(visit);

        await pumpConsultationScreen(
          tester,
          visit: visit,
          prescriptionsRepo: prescriptionsRepo,
          billsRepo: billsRepo,
          visitsRepo: visitsRepo,
        );

        final toggleFinder = find.byKey(const Key('rx_billing_toggle_switch'));
        await tester.ensureVisible(toggleFinder);
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();

        expect(find.text('Billing: Off'), findsOneWidget);

        await tester.tap(find.text('Save draft'));
        await tester.pumpAndSettle();

        final savedRx = await prescriptionsRepo.getPrescriptions();
        final savedBills = await billsRepo.streamAll().first;

        expect(savedRx, hasLength(1));
        expect(savedRx.first.status, PrescriptionStatus.draft);
        expect(savedBills, isEmpty);
      },
    );

    testWidgets(
      'Toggling billing OFF then back ON restores fee total and saves bill on send',
      (tester) async {
        final visit = buildSampleVisit();
        final prescriptionsRepo = LocalPrescriptionsRepository();
        final billsRepo = InMemoryBillsRepository();
        final visitsRepo = InMemoryVisitsRepository();
        await visitsRepo.upsertVisit(visit);

        await pumpConsultationScreen(
          tester,
          visit: visit,
          prescriptionsRepo: prescriptionsRepo,
          billsRepo: billsRepo,
          visitsRepo: visitsRepo,
        );

        final toggleFinder = find.byKey(const Key('rx_billing_toggle_switch'));

        // Toggle OFF
        await tester.ensureVisible(toggleFinder);
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();
        expect(find.text('Billing: Off'), findsOneWidget);

        // Toggle back ON -> fee fields & estimated bill are preserved
        await tester.tap(toggleFinder);
        await tester.pumpAndSettle();
        expect(find.text('Estimated bill '), findsOneWidget);

        // Save & send Rx with billing ON
        await tester.tap(find.text('Save & send Rx'));
        await tester.pumpAndSettle();

        final savedRx = await prescriptionsRepo.getPrescriptions();
        final savedBills = await billsRepo.streamAll().first;

        expect(savedRx, hasLength(1));
        expect(savedBills, hasLength(1));
        expect(savedBills.first.billSource, 'rx_generated');
        expect(savedBills.first.prescriptionId, savedRx.first.id);
      },
    );
  });
}
