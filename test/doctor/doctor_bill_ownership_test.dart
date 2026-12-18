import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/doctor/data/models/doctor_profile_rx.dart';
import 'package:ilarclinic/doctor/services/doctor_billing_service.dart';
import 'package:ilarclinic/doctor/ui/billing/doctor_bill_card.dart';
import 'package:ilarclinic/doctor/ui/billing/doctor_billing_screen.dart';
import 'package:ilarclinic/receptionist/data/models/bill_rx.dart';
import 'package:ilarclinic/receptionist/data/models/patient_rx.dart';
import 'package:ilarclinic/receptionist/providers/receptionist_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final drRamprasath = DoctorProfileRx.defaultDoctors.firstWhere(
    (d) => d.id == 'ramprasath',
  );
  final drAnuradha = DoctorProfileRx.defaultDoctors.firstWhere(
    (d) => d.id == 'anuradha',
  );

  final ramBill = BillRx(
    id: 'BILL-RAM-001',
    patientId: 'PAT-1',
    patientName: 'Arun Kumar',
    patientPhone: '+919898989898',
    doctorName: 'Dr. D. R. Ramprasath',
    doctorSpecialty: 'Orthopaedics',
    date: '2026-12-09',
    items: const [
      BillLineItem(
        id: 'i1',
        category: BillCategory.consultation,
        name: 'Consultation',
        amount: 600,
      ),
    ],
    totalAmount: 600,
    createdAt: DateTime.now(),
  );

  final anuBill = BillRx(
    id: 'BILL-ANU-001',
    patientId: 'PAT-1',
    patientName: 'Arun Kumar',
    patientPhone: '+919898989898',
    doctorName: 'Dr. L. V. Anuradha',
    doctorSpecialty: 'Obstetrics & Gynaecology',
    date: '2026-12-09',
    items: const [
      BillLineItem(
        id: 'i2',
        category: BillCategory.consultation,
        name: 'Gynae Consultation',
        amount: 700,
      ),
    ],
    totalAmount: 700,
    createdAt: DateTime.now(),
  );

  group('Doctor Bill Ownership & Scope Filter Tests', () {
    test('isBillOwnedByDoctor strictly distinguishes Ramprasath vs Anuradha',
        () {
      expect(
        DoctorBillingService.isBillOwnedByDoctor(ramBill, drRamprasath),
        isTrue,
      );
      expect(
        DoctorBillingService.isBillOwnedByDoctor(anuBill, drRamprasath),
        isFalse,
      );
      expect(
        DoctorBillingService.isBillOwnedByDoctor(anuBill, drAnuradha),
        isTrue,
      );
      expect(
        DoctorBillingService.isBillOwnedByDoctor(ramBill, drAnuradha),
        isFalse,
      );
    });

    testWidgets(
        'DoctorBillCard allows editing own bill and enforces VIEW ONLY for other doctor bill',
        (tester) async {
      // Default session is Dr. Ramprasath
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    DoctorBillCard(bill: ramBill),
                    DoctorBillCard(bill: anuBill),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Own bill has Edit / Mark Paid / Send to Patient / Delete; other doctor's bill does not
      expect(find.byTooltip('Edit Bill'), findsOneWidget);
      expect(find.text('Mark Paid'), findsOneWidget);
      expect(find.text('Send to Patient'), findsOneWidget);
      expect(find.byTooltip('Delete Bill'), findsOneWidget);

      // Other doctor's bill shows VIEW ONLY badge, and both still allow Share PDF
      expect(find.text('VIEW ONLY'), findsOneWidget);
      expect(find.byTooltip('Share PDF'), findsNWidgets(2));
    });

    testWidgets(
        'DoctorBillingScreen switches between My Bills and All Bills (showing other doctor bill as VIEW ONLY)',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            billsStreamProvider
                .overrideWith((ref) => Stream.value([ramBill, anuBill])),
            patientsStreamProvider
                .overrideWith((ref) => Stream.value(<PatientRx>[])),
          ],
          child: const MaterialApp(
            home: DoctorBillingScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default: My Bills
      expect(find.text('BILL-RAM-001'), findsOneWidget);
      expect(find.text('BILL-ANU-001'), findsNothing);

      // Switch to All Bills
      await tester.tap(find.text('All Bills').first);
      await tester.pumpAndSettle();

      expect(find.text('BILL-RAM-001'), findsOneWidget);
      expect(find.text('BILL-ANU-001'), findsOneWidget);
      expect(find.text('VIEW ONLY'), findsOneWidget);
    });
  });
}
