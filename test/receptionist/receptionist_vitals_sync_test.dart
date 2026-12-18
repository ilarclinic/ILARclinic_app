import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ilarclinic/core/models/visit_vitals.dart';
import 'package:ilarclinic/doctor/data/models/prescription_rx.dart';
import 'package:ilarclinic/doctor/data/repositories/prescriptions_repository.dart';
import 'package:ilarclinic/doctor/providers/doctor_providers.dart';
import 'package:ilarclinic/doctor/ui/consultation/consultation_screen.dart';
import 'package:ilarclinic/receptionist/data/models/clinic_config_rx.dart';
import 'package:ilarclinic/receptionist/data/models/patient_rx.dart';
import 'package:ilarclinic/receptionist/data/models/visit_rx.dart';
import 'package:ilarclinic/receptionist/data/repositories/bills_repository.dart';
import 'package:ilarclinic/receptionist/data/repositories/patients_repository.dart';
import 'package:ilarclinic/receptionist/data/repositories/staff_repository.dart';
import 'package:ilarclinic/receptionist/data/repositories/visits_repository.dart';
import 'package:ilarclinic/receptionist/providers/billing_provider.dart';
import 'package:ilarclinic/receptionist/providers/billing_service.dart';
import 'package:ilarclinic/receptionist/providers/receptionist_providers.dart';
import 'package:ilarclinic/receptionist/ui/new_patient/new_patient_controller.dart';
import 'package:ilarclinic/receptionist/ui/new_patient/new_patient_screen.dart';

void main() {
  group('VisitVitals & VisitRx Serialization Tests', () {
    test('VisitRx round-trips vitals cleanly and handles legacy missing vitals', () {
      final now = DateTime(2026, 12, 5, 9, 30);
      final withVitals = VisitRx(
        id: 'VISIT-1',
        patientId: 'PAT-1',
        patientName: 'Anitha',
        phone: '+919876543210',
        ageLabel: '29 yrs',
        gender: 'FEMALE',
        doctorId: 'anuradha',
        doctorName: 'Dr. L. V. Anuradha',
        date: '2026-12-05',
        source: VisitSource.walkin,
        tokenNo: 1,
        createdBy: 'Priya',
        createdAt: now,
        updatedAt: now,
        vitals: VisitVitals(
          spo2: '98',
          pulse: '76',
          bp: '120/80',
          temperature: '98.6',
          rr: '16',
          height: '165',
          weight: '64',
          pedalEdema: 'Grade 1+',
          recordedBy: 'Priya',
          recordedAt: now,
        ),
      );

      final parsed = VisitRx.fromJson(withVitals.toJson());
      expect(parsed.vitals, isNotNull);
      expect(parsed.vitals!.hasAnyValue, isTrue);
      expect(parsed.vitals!.spo2, '98');
      expect(parsed.vitals!.pulse, '76');
      expect(parsed.vitals!.bp, '120/80');
      expect(parsed.vitals!.temperature, '98.6');
      expect(parsed.vitals!.rr, '16');
      expect(parsed.vitals!.height, '165');
      expect(parsed.vitals!.weight, '64');
      expect(parsed.vitals!.pedalEdema, 'Grade 1+');
      expect(parsed.vitals!.recordedBy, 'Priya');

      // Legacy VisitRx without vitals key
      final legacyJson = withVitals.toJson()..remove('vitals');
      final legacyParsed = VisitRx.fromJson(legacyJson);
      expect(legacyParsed.vitals, isNull);
    });
  });

  group('Receptionist Controller Vitals Persistence Tests', () {
    test('Walk-in registration saves entered vitals onto created VisitRx', () async {
      final patientsRepo = InMemoryPatientsRepository();
      final visitsRepo = InMemoryVisitsRepository();
      final billsRepo = InMemoryBillsRepository();
      final staffRepo = InMemoryStaffRepository();
      final billingService = BillingService(billsRepo);
      final billingProvider = BillingProvider(billingService, patientsRepo);

      final controller = NewPatientController(
        patientsRepo,
        visitsRepo,
        billingProvider,
        staffRepo,
      );

      const config = ClinicConfig(
        doctors: [
          DoctorConfig(
            id: 'anuradha',
            name: 'Dr. L. V. Anuradha',
            specialty: 'Gynaecology',
            specialtySubtitle: 'OBG',
          ),
        ],
      );

      controller.setPhone('9876543210');
      controller.setName('Kavitha S');
      controller.setAge(30);
      controller.setGender(Gender.female);
      controller.setDoctor('anuradha');
      controller.setDeskConsent(true);
      controller.setSpo2('99');
      controller.setPulse('78');
      controller.setBp('118/76');
      controller.setTemperature('98.4');
      controller.setRr('16');
      controller.setHeight('160');
      controller.setWeight('58');
      controller.setPedalEdema('Grade 1+');

      final token = await controller.submitAddPatient(config);
      expect(token, 1);

      final visits = await visitsRepo.streamAll().first;
      expect(visits, hasLength(1));
      final savedVitals = visits.first.vitals;
      expect(savedVitals, isNotNull);
      expect(savedVitals!.spo2, '99');
      expect(savedVitals.pulse, '78');
      expect(savedVitals.bp, '118/76');
      expect(savedVitals.temperature, '98.4');
      expect(savedVitals.rr, '16');
      expect(savedVitals.height, '160');
      expect(savedVitals.weight, '58');
      expect(savedVitals.pedalEdema, 'Grade 1+');
      expect(savedVitals.recordedBy, 'Receptionist');
    });

    test('Walk-in registration succeeds cleanly when vitals are left empty', () async {
      final patientsRepo = InMemoryPatientsRepository();
      final visitsRepo = InMemoryVisitsRepository();
      final billsRepo = InMemoryBillsRepository();
      final staffRepo = InMemoryStaffRepository();
      final billingProvider = BillingProvider(
        BillingService(billsRepo),
        patientsRepo,
      );

      final controller = NewPatientController(
        patientsRepo,
        visitsRepo,
        billingProvider,
        staffRepo,
      );

      const config = ClinicConfig(
        doctors: [
          DoctorConfig(
            id: 'ramprasath',
            name: 'Dr. D. R. Ramprasath',
            specialty: 'Orthopaedics',
            specialtySubtitle: 'Ortho',
          ),
        ],
      );

      controller.setPhone('9123456789');
      controller.setName('Suresh K');
      controller.setAge(42);
      controller.setGender(Gender.male);
      controller.setDoctor('ramprasath');
      controller.setDeskConsent(true);

      final token = await controller.submitAddPatient(config);
      expect(token, 1);

      final visits = await visitsRepo.streamAll().first;
      expect(visits, hasLength(1));
      expect(visits.first.vitals, isNull);
    });
  });

  group('Receptionist UI & Doctor New Rx Pre-Fill Widget Tests', () {
    testWidgets('Receptionist NewPatientScreen renders all vitals inputs and binds to state', (tester) async {
      tester.view.physicalSize = const Size(1440, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final patientsRepo = InMemoryPatientsRepository();
      final visitsRepo = InMemoryVisitsRepository();
      final billsRepo = InMemoryBillsRepository();
      final staffRepo = InMemoryStaffRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            patientsRepositoryProvider.overrideWithValue(patientsRepo),
            visitsRepositoryProvider.overrideWithValue(visitsRepo),
            billsRepositoryProvider.overrideWithValue(billsRepo),
            staffRepositoryProvider.overrideWithValue(staffRepo),
            clinicConfigStreamProvider.overrideWith(
              (_) => Stream.value(const ClinicConfig()),
            ),
            visitsStreamProvider.overrideWith((_) => Stream.value(const [])),
          ],
          child: const MaterialApp(home: NewPatientScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Vitals'), findsOneWidget);
      expect(find.text('Optional · Syncs to Doctor Rx'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('rec_vital_bp')));
      await tester.enterText(find.byKey(const Key('rec_vital_spo2')), '98');
      await tester.enterText(find.byKey(const Key('rec_vital_pulse')), '74');
      await tester.enterText(find.byKey(const Key('rec_vital_bp')), '120/80');
      await tester.enterText(find.byKey(const Key('rec_vital_temp')), '98.6');
      await tester.enterText(find.byKey(const Key('rec_vital_rr')), '16');
      await tester.enterText(find.byKey(const Key('rec_vital_height')), '168');
      await tester.enterText(find.byKey(const Key('rec_vital_weight')), '65');
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(NewPatientScreen)),
      );
      final vitals = container.read(newPatientControllerProvider).buildVitals();
      expect(vitals, isNotNull);
      expect(vitals!.spo2, '98');
      expect(vitals.pulse, '74');
      expect(vitals.bp, '120/80');
      expect(vitals.temperature, '98.6');
      expect(vitals.rr, '16');
      expect(vitals.height, '168');
      expect(vitals.weight, '65');
    });

    testWidgets(
      'Doctor opening New Rx sees vitals already entered by receptionist',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 950);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final now = DateTime(2026, 12, 5, 9, 30);
        final visit = VisitRx(
          id: 'visit_vitals_prefill_1',
          patientId: 'pat_prefill_1',
          patientName: 'Lakshmi R',
          phone: '+919876500001',
          ageLabel: '28 yrs',
          gender: 'Female',
          doctorId: 'anuradha',
          doctorName: 'Dr. L. V. Anuradha',
          date: '2026-12-05',
          source: VisitSource.walkin,
          tokenNo: 3,
          status: VisitStatus.inConsultation,
          createdBy: 'Priya',
          createdAt: now,
          updatedAt: now,
          vitals: VisitVitals(
            spo2: '98',
            pulse: '76',
            bp: '122/80',
            temperature: '99.1',
            rr: '18',
            height: '162',
            weight: '61',
            pedalEdema: 'Grade 1+',
            recordedBy: 'Priya',
            recordedAt: now,
          ),
        );

        final prescriptionsRepo = LocalPrescriptionsRepository();
        final billsRepo = InMemoryBillsRepository();
        final visitsRepo = InMemoryVisitsRepository();
        await visitsRepo.upsertVisit(visit);

        final router = GoRouter(
          initialLocation: '/consultation',
          routes: [
            GoRoute(
              path: '/consultation',
              builder: (_, _) => DoctorConsultationScreen(visitId: visit.id),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              prescriptionsRepositoryProvider.overrideWithValue(
                prescriptionsRepo,
              ),
              billsRepositoryProvider.overrideWithValue(billsRepo),
              visitsRepositoryProvider.overrideWithValue(visitsRepo),
              visitsStreamProvider.overrideWith((_) => Stream.value([visit])),
              prescriptionsStreamProvider.overrideWith(
                (_) => Stream.value(const <PrescriptionRx>[]),
              ),
              billsStreamProvider.overrideWith((_) => Stream.value(const [])),
              activeBellCallStreamProvider.overrideWith(
                (_) => Stream.value(null),
              ),
              medicinesStreamProvider.overrideWith(
                (_) => Stream.value(const []),
              ),
              medicinesCatalogueAsyncProvider.overrideWith(
                (_) async => const [],
              ),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Pre-filled by Priya'), findsOneWidget);
        expect(find.text('98'), findsWidgets);
        expect(find.text('76'), findsWidgets);
        expect(find.text('122/80'), findsWidgets);
        expect(find.text('99.1'), findsWidgets);
        expect(find.text('18'), findsWidgets);
        expect(find.text('162'), findsWidgets);
        expect(find.text('61'), findsWidgets);
        expect(find.text('Grade 1+'), findsOneWidget);
      },
    );
  });
}
