import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/utils/bill_category_detector.dart';
import 'package:ilarclinic/doctor/providers/patient_bills_provider.dart';
import 'package:ilarclinic/doctor/ui/billing/doctor_bill_creator_sheet.dart';
import 'package:ilarclinic/doctor/ui/billing/doctor_bill_editor_sheet.dart';
import 'package:ilarclinic/doctor/ui/billing/doctor_bill_review_sheet.dart';
import 'package:ilarclinic/receptionist/data/models/bill_rx.dart';
import 'package:ilarclinic/receptionist/data/models/patient_rx.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final samplePatient = PatientRx(
    id: 'PAT-1',
    name: 'Test Patient',
    phone: '+919898989898',
    ageValue: 30,
    ageUnit: AgeUnit.years,
    ageRecordedOn: DateTime(2026, 12, 8),
    gender: Gender.male,
    createdAt: DateTime(2026, 12, 8),
    createdBy: 'doctor',
  );

  final sampleBill = BillRx(
    id: 'BILL-20261208-001',
    patientId: 'PAT-1',
    patientName: 'Test Patient',
    patientPhone: '+919898989898',
    doctorName: 'Dr. D. R. Ramprasath',
    doctorSpecialty: 'Orthopedic Surgeon',
    date: '2026-12-08',
    items: const [
      BillLineItem(
        id: 'i1',
        category: BillCategory.consultation,
        name: 'Consultation Fee',
        amount: 600,
      ),
    ],
    totalAmount: 600,
    createdAt: DateTime(2026, 12, 8),
  );

  group('BillCategoryDetector Tests', () {
    test('Accurately detects all 7 BillCategory values from descriptions', () {
      expect(
        BillCategoryDetector.detect('First Visit Registration'),
        BillCategory.registration,
      );
      expect(
        BillCategoryDetector.detect('Consultation Fee'),
        BillCategory.consultation,
      );
      expect(
        BillCategoryDetector.detect('Follow-up Visit'),
        BillCategory.consultation,
      );
      expect(
        BillCategoryDetector.detect('Tablet Paracetamol'),
        BillCategory.medicine,
      );
      expect(
        BillCategoryDetector.detect('Knee X-Ray AP/Lat'),
        BillCategory.xray,
      );
      expect(
        BillCategoryDetector.detect('Wound Dressing'),
        BillCategory.procedure,
      );
      expect(
        BillCategoryDetector.detect('Knee Arthroscopy'),
        BillCategory.surgery,
      );
      expect(
        BillCategoryDetector.detect('Medical Certificate'),
        BillCategory.others,
      );
    });
  });

  group('Minimal Create, Edit & Review Bill Sheets', () {
    testWidgets(
        'DoctorBillCreatorSheet hides Category dropdown and shows quick presets',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            patientBillsProvider('PAT-1').overrideWith((ref) => const []),
          ],
          child: MaterialApp(
            home: DoctorBillCreatorSheet(patient: samplePatient),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DropdownButtonFormField<BillCategory>), findsNothing);
      expect(find.text('Category'), findsNothing);
      expect(find.text('Consultation ₹600'), findsOneWidget);
      expect(find.text('X-Ray ₹800'), findsOneWidget);
    });

    testWidgets('DoctorBillEditorSheet hides Category dropdown',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: DoctorBillEditorSheet(bill: sampleBill),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DropdownButtonFormField<BillCategory>), findsNothing);
      expect(find.text('Category'), findsNothing);
      expect(find.text('Consultation Fee'), findsOneWidget);
    });

    testWidgets('DoctorBillReviewSheet hides Category dropdown',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: DoctorBillReviewSheet(bill: sampleBill),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DropdownButtonFormField<BillCategory>), findsNothing);
      expect(find.text('Category'), findsNothing);
      expect(find.text('Consultation Fee'), findsOneWidget);
    });
  });
}
