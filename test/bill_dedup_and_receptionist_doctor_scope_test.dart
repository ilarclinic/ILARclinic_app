import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ilarclinic/core/utils/bill_line_item_deduplicator.dart';
import 'package:ilarclinic/doctor/ui/billing/doctor_bill_creator_sheet.dart';
import 'package:ilarclinic/receptionist/data/models/patient_rx.dart';
import 'package:ilarclinic/receptionist/data/repositories/bills_repository.dart';
import 'package:ilarclinic/receptionist/data/repositories/patients_repository.dart';
import 'package:ilarclinic/receptionist/data/repositories/staff_repository.dart';
import 'package:ilarclinic/receptionist/data/repositories/surgeries_repository.dart';
import 'package:ilarclinic/receptionist/data/repositories/visits_repository.dart';
import 'package:ilarclinic/receptionist/providers/receptionist_doctor_scope_provider.dart';
import 'package:ilarclinic/receptionist/providers/receptionist_providers.dart';
import 'package:ilarclinic/receptionist/ui/billing/billing_controller.dart';
import 'package:ilarclinic/receptionist/ui/new_patient/new_patient_controller.dart';
import 'package:ilarclinic/receptionist/ui/queue/queue_controller.dart';
import 'package:ilarclinic/receptionist/ui/select_doctor/receptionist_doctor_select_screen.dart';
import 'package:ilarclinic/receptionist/ui/surgeries/surgeries_controller.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('BillLineItemDeduplicator prevents case and whitespace duplicates', () {
    expect(
      BillLineItemDeduplicator.containsName(
        ['Consultation Fee', 'X-Ray'],
        '  consultation   fee ',
      ),
      isTrue,
    );
    expect(
      BillLineItemDeduplicator.containsName(
        ['Consultation Fee'],
        'Follow-up Fee',
      ),
      isFalse,
    );
    expect(
      BillLineItemDeduplicator.findFirstDuplicate(
        ['Consultation Fee', 'Dressing', 'dressing'],
      ),
      'dressing',
    );
    expect(
      BillLineItemDeduplicator.findFirstDuplicate(
        ['Consultation Fee', 'Dressing'],
      ),
      isNull,
    );
  });

  testWidgets('DoctorBillCreatorSheet blocks duplicate preset line items',
      (tester) async {
    final now = DateTime.now();
    final patient = PatientRx(
      id: 'pat_1',
      name: 'Adil',
      phone: '+919898989898',
      ageValue: 30,
      ageUnit: AgeUnit.years,
      ageRecordedOn: now,
      gender: Gender.male,
      createdBy: 'test',
      createdAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: DoctorBillCreatorSheet(patient: patient),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap Follow-up preset once -> added (total 2 rows: Consultation Fee + Follow-up)
    await tester.tap(find.text('Follow-up ₹400'));
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNWidgets(4)); // 2 rows * 2 fields

    // Tap Follow-up preset again -> blocked as duplicate, still 2 rows!
    await tester.tap(find.text('Follow-up ₹400'));
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNWidgets(4));
  });

  for (final viewport in [
    (name: 'Mobile 360x780', size: const Size(360, 780)),
    (name: 'Desktop 1280x800', size: const Size(1280, 800)),
  ]) {
    testWidgets(
      'ReceptionistDoctorSelectScreen renders without overflow and syncs all controllers on ${viewport.name}',
      (tester) async {
        tester.view.physicalSize = viewport.size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var chosen = false;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              patientsRepositoryProvider
                  .overrideWithValue(InMemoryPatientsRepository()),
              visitsRepositoryProvider
                  .overrideWithValue(InMemoryVisitsRepository()),
              billsRepositoryProvider
                  .overrideWithValue(InMemoryBillsRepository()),
              surgeriesRepositoryProvider
                  .overrideWithValue(InMemorySurgeriesRepository()),
              staffRepositoryProvider
                  .overrideWithValue(InMemoryStaffRepository()),
            ],
            child: MaterialApp(
              home: ReceptionistDoctorSelectScreen(
                onDoctorChosen: () => chosen = true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Select Doctor Desk'), findsOneWidget);
        expect(find.text('Dr. L. V. Anuradha'), findsOneWidget);
        expect(find.text('Dr. D. R. Ramprasath'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Dr. L. V. Anuradha'));
        await tester.pumpAndSettle();
        expect(chosen, isTrue);

        final container = ProviderScope.containerOf(
          tester.element(find.byType(ReceptionistDoctorSelectScreen)),
        );
        expect(
          container.read(receptionistDoctorScopeProvider).doctorId,
          'anuradha',
        );
        expect(container.read(queueControllerProvider).selectedDoctorId, 'anuradha');
        expect(
          container.read(surgeriesControllerProvider).selectedDoctorId,
          'anuradha',
        );
        expect(
          container.read(billingControllerProvider).selectedDoctor,
          'L. V. Anuradha',
        );
        expect(
          container.read(newPatientControllerProvider).selectedDoctorId,
          'anuradha',
        );
      },
    );
  }
}
