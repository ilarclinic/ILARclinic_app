import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/doctor/data/models/prescription_rx.dart';
import 'package:ilarclinic/doctor/providers/app_registrations_provider.dart';
import 'package:ilarclinic/doctor/providers/doctor_providers.dart';
import 'package:ilarclinic/doctor/services/doctor_billing_service.dart';
import 'package:ilarclinic/doctor/ui/billing/doctor_bill_card.dart';
import 'package:ilarclinic/doctor/ui/billing/doctor_billing_screen.dart';
import 'package:ilarclinic/doctor/ui/insights/insights_screen.dart';
import 'package:ilarclinic/receptionist/data/models/bill_rx.dart';
import 'package:ilarclinic/receptionist/data/models/patient_rx.dart';
import 'package:ilarclinic/receptionist/data/models/surgery_rx.dart';
import 'package:ilarclinic/receptionist/data/models/visit_rx.dart';
import 'package:ilarclinic/receptionist/data/repositories/bills_repository.dart';
import 'package:ilarclinic/receptionist/providers/billing_service.dart';
import 'package:ilarclinic/receptionist/providers/receptionist_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleBills = [
    BillRx(
      id: 'BILL-20261207-001',
      patientId: 'PAT-1',
      patientName: 'Arun Kumar',
      patientPhone: '9876543210',
      doctorName: 'Dr. Ramprasath',
      doctorSpecialty: 'Orthopedic Surgeon',
      date: '2026-12-07',
      items: const [
        BillLineItem(
          id: 'i1',
          category: BillCategory.consultation,
          name: 'Consultation Fee',
          amount: 600,
        ),
      ],
      totalAmount: 600,
      paymentStatus: PaymentStatus.pending,
      createdAt: DateTime.now(),
      createdByRole: 'doctor',
      billSource: 'rx_generated',
      reviewStatus: 'none',
    ),
    BillRx(
      id: 'BILL-20261207-002',
      patientId: 'PAT-2',
      patientName: 'Priya Sharma',
      patientPhone: '9876500001',
      doctorName: 'Dr. Ramprasath',
      doctorSpecialty: 'Orthopedic Surgeon',
      date: '2026-12-07',
      items: const [
        BillLineItem(
          id: 'i2',
          category: BillCategory.xray,
          name: 'Knee X-Ray',
          amount: 900,
        ),
      ],
      totalAmount: 900,
      paymentStatus: PaymentStatus.paid,
      paymentMethod: PaymentMethod.upi,
      paidAt: DateTime.now(),
      createdAt: DateTime.now(),
      createdByRole: 'receptionist',
      billSource: 'receptionist_created',
      reviewStatus: 'approved',
    ),
  ];

  group('Doctor Billing Service & Flows', () {
    test('updateBillItems updates line items and totalAmount on unpaid bills',
        () async {
      final repo = InMemoryBillsRepository();
      final service = DoctorBillingService(repo, BillingService(repo));

      await repo.createBill(sampleBills.first);

      await service.updateBillItems('BILL-20261207-001', const [
        BillLineItem(
          id: 'i1',
          category: BillCategory.consultation,
          name: 'Consultation Fee',
          amount: 700,
        ),
        BillLineItem(
          id: 'i2',
          category: BillCategory.procedure,
          name: 'Dressing',
          amount: 300,
        ),
      ]);

      final updated = await repo.getById('BILL-20261207-001');
      expect(updated, isNotNull);
      expect(updated!.items.length, 2);
      expect(updated.totalAmount, 1000);
    });

    testWidgets(
        'DoctorBillCard shows Edit, Mark Paid (with Cash/UPI/Card picker), Delete, and hides Send SMS',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: DoctorBillCard(
                  bill: sampleBills.first,
                  showPatientInfo: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Edit Bill'), findsOneWidget);
      expect(find.text('Mark Paid'), findsOneWidget);
      expect(find.byTooltip('Delete Bill'), findsOneWidget);
      expect(find.textContaining('Send SMS'), findsNothing);

      // Tapping Mark Paid opens Cash / UPI / Card picker
      await tester.tap(find.text('Mark Paid'));
      await tester.pumpAndSettle();

      expect(find.text('Select Payment Method'), findsOneWidget);
      expect(find.text('Cash'), findsOneWidget);
      expect(find.text('UPI'), findsOneWidget);
      expect(find.text('Card'), findsOneWidget);
    });
  });

  group('DoctorBillingScreen & InsightsScreen Separation', () {
    testWidgets(
        'DoctorBillingScreen displays Finance Insights and supports patient search filtering',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            billsStreamProvider.overrideWith((ref) => Stream.value(sampleBills)),
            patientsStreamProvider
                .overrideWith((ref) => Stream.value(<PatientRx>[])),
          ],
          child: const MaterialApp(
            home: DoctorBillingScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Billing & Finance'), findsOneWidget);
      expect(find.text('Collected'), findsOneWidget);
      expect(find.text('Pending'), findsWidgets);
      expect(find.text('Total Billed'), findsOneWidget);
      expect(find.text('Revenue By Category'), findsOneWidget);
      expect(find.text('All Bills'), findsWidgets);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('BILL-20261207-001'), findsOneWidget);
      expect(find.text('BILL-20261207-002'), findsOneWidget);

      // Filter by patient name via search box
      await tester.enterText(find.byType(TextField).first, 'Priya');
      await tester.pumpAndSettle();

      expect(find.text('All Bills'), findsWidgets);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('BILL-20261207-002'), findsOneWidget);
      expect(find.text('BILL-20261207-001'), findsNothing);
    });

    testWidgets('InsightsScreen no longer shows Finance & Billing tab',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            visitsStreamProvider
                .overrideWith((ref) => Stream.value(<VisitRx>[])),
            prescriptionsStreamProvider
                .overrideWith((ref) => Stream.value(<PrescriptionRx>[])),
            surgeriesStreamProvider
                .overrideWith((ref) => Stream.value(<SurgeryRx>[])),
            patientsStreamProvider
                .overrideWith((ref) => Stream.value(<PatientRx>[])),
            appRegistrationsStatsProvider
                .overrideWith((ref) => Stream.value(AppRegistrationStats.empty)),
          ],
          child: const MaterialApp(
            home: InsightsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Practice Insights'), findsOneWidget);
      expect(find.text('Finance & Billing'), findsNothing);
    });
  });
}
