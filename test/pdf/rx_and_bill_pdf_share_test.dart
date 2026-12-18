import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/providers/session_provider.dart';
import 'package:ilarclinic/core/services/bill_pdf_service.dart';
import 'package:ilarclinic/core/services/prescription_pdf_service.dart';
import 'package:ilarclinic/doctor/data/models/prescription_rx.dart';
import 'package:ilarclinic/doctor/ui/billing/doctor_bill_card.dart';
import 'package:ilarclinic/features/records/ui/records_screen.dart';
import 'package:ilarclinic/receptionist/data/models/bill_rx.dart';
import 'package:ilarclinic/receptionist/data/repositories/bills_repository.dart';
import 'package:ilarclinic/receptionist/providers/receptionist_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleBillSent = BillRx(
    id: 'BILL-20261208-001',
    patientId: 'PAT-9898',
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
    paymentStatus: PaymentStatus.paid,
    paymentMethod: PaymentMethod.upi,
    paidAt: DateTime(2026, 12, 8),
    createdAt: DateTime(2026, 12, 8),
    sentToPatient: true,
  );

  final sampleBillUnsent = BillRx(
    id: 'BILL-20261208-002',
    patientId: 'PAT-9898',
    patientName: 'Test Patient',
    patientPhone: '+919898989898',
    doctorName: 'Dr. D. R. Ramprasath',
    doctorSpecialty: 'Orthopedic Surgeon',
    date: '2026-12-08',
    items: const [
      BillLineItem(
        id: 'i2',
        category: BillCategory.xray,
        name: 'X-Ray',
        amount: 800,
      ),
    ],
    totalAmount: 800,
    paymentStatus: PaymentStatus.pending,
    createdAt: DateTime(2026, 12, 8),
    sentToPatient: false,
  );

  group('Bill PDF Generation & Sent-to-Patient Flow', () {
    test('BillPdfService.generatePdfBytes produces valid %PDF document',
        () async {
      final bytes = await BillPdfService.generatePdfBytes(bill: sampleBillSent);
      expect(bytes, isNotEmpty);
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('BillRx sentToPatient serializes and repository updates it', () async {
      final repo = InMemoryBillsRepository();
      await repo.createBill(sampleBillUnsent);
      expect((await repo.getById(sampleBillUnsent.id))!.sentToPatient, isFalse);

      await repo.setSentToPatient(sampleBillUnsent.id, true);
      final updated = await repo.getById(sampleBillUnsent.id);
      expect(updated!.sentToPatient, isTrue);
      expect(updated.storedInPatient, isTrue);

      final roundTrip = BillRx.fromJson(updated.toJson());
      expect(roundTrip.sentToPatient, isTrue);
    });

    testWidgets('DoctorBillCard shows Share PDF and Send to Patient actions',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    DoctorBillCard(bill: sampleBillUnsent),
                    DoctorBillCard(bill: sampleBillSent),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Share PDF'), findsNWidgets(2));
      expect(find.text('Send to Patient'), findsOneWidget);
      expect(find.text('Sent to Patient'), findsOneWidget);
    });

    testWidgets(
        'Patient RecordsScreen renders Prescriptions and Bills tabs and displays only sentToPatient bills',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            initialSessionProvider.overrideWithValue(
              const SessionState(
                phone: '+919898989898',
                role: UserRole.patient,
                name: 'Test Patient',
              ),
            ),
            billsStreamProvider.overrideWith(
              (ref) => Stream.value([sampleBillSent, sampleBillUnsent]),
            ),
          ],
          child: const MaterialApp(
            home: RecordsScreen(initialTabIndex: 1),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Prescriptions'), findsOneWidget);
      expect(find.text('Bills'), findsNWidgets(2));
      expect(find.text('0'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('BILL-20261208-001'), findsOneWidget);
      expect(find.text('BILL-20261208-002'), findsNothing);
      expect(find.text('Share as PDF'), findsOneWidget);
    });

    test(
        'PrescriptionPdfService.generatePdfBytes renders 1:1 letterhead format across all 6 languages',
        () async {
      final rx = PrescriptionRx(
        id: 'RX-20261208-001',
        visitId: 'V-1',
        patientId: 'PAT-9898',
        patientName: 'Test Patient',
        patientPhone: '+919898989898',
        patientAge: '34',
        patientGender: 'Male',
        doctorId: 'ramprasath',
        doctorName: 'Dr. D. R. Ramprasath',
        doctorSpecialty: 'Orthopedic Surgeon',
        doctorQualifications: 'D.Ortho., DNB (Ortho)',
        doctorRegNo: '87910',
        date: '2026-12-08',
        chiefComplaints: 'Right knee pain',
        diagnosis: 'Knee Osteoarthritis',
        clinicalFindings: 'Mild effusion',
        bp: '120/80',
        pulse: '76',
        spo2: '99',
        temperature: '98.4',
        weight: '72',
        medicines: const [
          PrescribedMedicineRx(
            id: 'd1',
            brandName: 'Dolo 650',
            genericComposition: 'Paracetamol',
            form: 'Tablet',
            strength: '650mg',
            frequency: '1-0-1',
            timing: 'After Food',
            duration: '5 days',
          ),
        ],
        procedureAdvised: 'Knee Arthroscopy',
        investigationsAdvised: const ['X-Ray Knee AP/Lat'],
        dietInstructions: 'Rest and ice pack',
        followUpDays: 7,
        createdAt: DateTime(2026, 12, 8),
        updatedAt: DateTime(2026, 12, 8),
      );

      for (final code in ['en', 'ta', 'hi', 'te', 'ml', 'kn']) {
        final bytes = await PrescriptionPdfService.generatePdfBytes(
          rx: rx,
          languageCode: code,
        );
        expect(bytes, isNotEmpty);
        expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      }
    });
  });
}
