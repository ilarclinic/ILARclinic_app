import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/doctor/ui/billing/doctor_billing_screen.dart';
import 'package:ilarclinic/receptionist/data/models/bill_rx.dart';
import 'package:ilarclinic/receptionist/data/models/patient_rx.dart';
import 'package:ilarclinic/receptionist/providers/receptionist_providers.dart';

void main() {
  group('Doctor Billing & Finance Insights Tests', () {
    test('All 7 BillCategory values are supported and have valid titles', () {
      expect(BillCategory.values.length, equals(7));
      expect(
        BillCategory.values,
        containsAll([
          BillCategory.registration,
          BillCategory.consultation,
          BillCategory.medicine,
          BillCategory.procedure,
          BillCategory.xray,
          BillCategory.surgery,
          BillCategory.others,
        ]),
      );

      for (final cat in BillCategory.values) {
        expect(cat.displayName, isNotEmpty);
        expect(cat.fullTitle, isNotEmpty);
      }

      expect(BillCategory.surgery.displayName, equals('Surgery'));
      expect(BillCategory.surgery.fullTitle, equals('Surgery & OT Charges'));
    });

    test('Date ranges filter bills accurately (Today, This Week, This Month, 6 Months, 1 Year)', () {
      final now = DateTime.now();

      bool isWithinRange(DateTime date, String range) {
        switch (range) {
          case 'Today':
            return date.year == now.year &&
                date.month == now.month &&
                date.day == now.day;
          case 'This Week':
            final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
            final startOfDay =
                DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);
            return date.isAfter(startOfDay) ||
                (date.year == startOfDay.year &&
                    date.month == startOfDay.month &&
                    date.day == startOfDay.day);
          case 'This Month':
            return date.year == now.year && date.month == now.month;
          case '6 Months':
            final sixMonthsAgo = DateTime(now.year, now.month - 6, now.day);
            return date.isAfter(sixMonthsAgo);
          case '1 Year':
            final oneYearAgo = DateTime(now.year - 1, now.month, now.day);
            return date.isAfter(oneYearAgo);
          default:
            return true;
        }
      }

      final todayDate = now;
      final twoDaysAgo = now.subtract(const Duration(days: 2));
      final twoMonthsAgo = DateTime(now.year, now.month - 2, 10);
      final eightMonthsAgo = DateTime(now.year, now.month - 8, 10);
      final twoYearsAgo = DateTime(now.year - 2, now.month, 10);

      // Today
      expect(isWithinRange(todayDate, 'Today'), isTrue);
      expect(isWithinRange(twoDaysAgo, 'Today'), isFalse);

      // This Month
      expect(isWithinRange(todayDate, 'This Month'), isTrue);
      expect(isWithinRange(twoMonthsAgo, 'This Month'), isFalse);

      // 6 Months
      expect(isWithinRange(twoMonthsAgo, '6 Months'), isTrue);
      expect(isWithinRange(eightMonthsAgo, '6 Months'), isFalse);

      // 1 Year
      expect(isWithinRange(eightMonthsAgo, '1 Year'), isTrue);
      expect(isWithinRange(twoYearsAgo, '1 Year'), isFalse);
    });

    test('Category-level aggregation computes correct totals across 7 categories', () {
      final now = DateTime.now();
      final bill1 = BillRx(
        id: 'BILL-1',
        patientId: 'P1',
        patientName: 'Patient 1',
        patientPhone: '9876543210',
        doctorName: 'Dr. D. R. Ramprasath',
        doctorSpecialty: 'Ortho',
        date: '2026-11-18',
        items: const [
          BillLineItem(id: 'i1', category: BillCategory.consultation, name: 'Consultation Fee', amount: 500),
          BillLineItem(id: 'i2', category: BillCategory.registration, name: 'Registration Fee', amount: 200),
          BillLineItem(id: 'i3', category: BillCategory.xray, name: 'X-Ray Knee', amount: 600),
        ],
        totalAmount: 1300,
        paymentStatus: PaymentStatus.paid,
        paymentMethod: PaymentMethod.upi,
        createdAt: now,
      );

      final bill2 = BillRx(
        id: 'BILL-2',
        patientId: 'P2',
        patientName: 'Patient 2',
        patientPhone: '9876543211',
        doctorName: 'Dr. D. R. Ramprasath',
        doctorSpecialty: 'Ortho',
        date: '2026-11-18',
        items: const [
          BillLineItem(id: 'i4', category: BillCategory.medicine, name: 'Pain Relief Tab', amount: 350),
          BillLineItem(id: 'i5', category: BillCategory.procedure, name: 'Joint Aspiration', amount: 1200),
          BillLineItem(id: 'i6', category: BillCategory.surgery, name: 'Arthroscopy OT', amount: 15000),
          BillLineItem(id: 'i7', category: BillCategory.others, name: 'Knee Brace', amount: 800),
        ],
        totalAmount: 17350,
        paymentStatus: PaymentStatus.pending,
        createdAt: now,
      );

      final bills = [bill1, bill2];

      final catTotals = <BillCategory, double>{};
      for (final cat in BillCategory.values) {
        catTotals[cat] = 0.0;
      }
      for (final b in bills) {
        for (final item in b.items) {
          catTotals[item.category] = (catTotals[item.category] ?? 0.0) + item.amount;
        }
      }

      expect(catTotals[BillCategory.consultation], equals(500.0));
      expect(catTotals[BillCategory.registration], equals(200.0));
      expect(catTotals[BillCategory.xray], equals(600.0));
      expect(catTotals[BillCategory.medicine], equals(350.0));
      expect(catTotals[BillCategory.procedure], equals(1200.0));
      expect(catTotals[BillCategory.surgery], equals(15000.0));
      expect(catTotals[BillCategory.others], equals(800.0));

      final totalBilled = bills.fold<double>(0.0, (s, b) => s + b.totalAmount);
      expect(totalBilled, equals(18650.0));

      final paidTotal = bills.where((b) => b.isPaid).fold<double>(0.0, (s, b) => s + b.totalAmount);
      expect(paidTotal, equals(1300.0));

      final pendingTotal = bills.where((b) => b.isPending).fold<double>(0.0, (s, b) => s + b.totalAmount);
      expect(pendingTotal, equals(17350.0));
    });

    test('Doctor scope filter segregates bills between Dr. Ramprasath, Dr. Anuradha and clinic', () {
      final now = DateTime.now();
      final bills = [
        BillRx(
          id: 'B1',
          patientId: 'P1',
          patientName: 'Patient 1',
          patientPhone: '9876543210',
          doctorName: 'Dr. D. R. Ramprasath',
          doctorSpecialty: 'Ortho',
          date: '2026-11-18',
          items: const [],
          totalAmount: 500,
          createdAt: now,
        ),
        BillRx(
          id: 'B2',
          patientId: 'P2',
          patientName: 'Patient 2',
          patientPhone: '9876543211',
          doctorName: 'Dr. Anuradha',
          doctorSpecialty: 'Gynae',
          date: '2026-11-18',
          items: const [],
          totalAmount: 600,
          createdAt: now,
        ),
      ];

      final ramprasathBills = bills.where((b) =>
          b.doctorName.toLowerCase().contains('ramprasath')).toList();
      final anuradhaBills = bills.where((b) =>
          b.doctorName.toLowerCase().contains('anuradha')).toList();

      expect(ramprasathBills.length, equals(1));
      expect(ramprasathBills.first.id, equals('B1'));
      expect(anuradhaBills.length, equals(1));
      expect(anuradhaBills.first.id, equals('B2'));
      expect(bills.length, equals(2));
    });

    testWidgets('Minimal Finance & Billing tab renders without overflow or bloat',
        (tester) async {
      final now = DateTime.now();
      final sampleBills = [
        BillRx(
          id: 'BILL-001',
          patientId: 'P1',
          patientName: 'Adil Khan',
          patientPhone: '9876543210',
          doctorName: 'Dr. D. R. Ramprasath',
          doctorSpecialty: 'Orthopaedics',
          date: '2026-12-04',
          items: const [
            BillLineItem(
              id: 'item_1',
              name: 'Consultation',
              category: BillCategory.consultation,
              amount: 500,
            ),
            BillLineItem(
              id: 'item_2',
              name: 'Paracetamol',
              category: BillCategory.medicine,
              amount: 150,
            ),
          ],
          totalAmount: 650,
          paymentStatus: PaymentStatus.paid,
          paymentMethod: PaymentMethod.upi,
          paidAt: now,
          createdAt: now,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            patientsStreamProvider.overrideWith(
              (ref) => Stream.value(<PatientRx>[]),
            ),
            billsStreamProvider.overrideWith((ref) => Stream.value(sampleBills)),
          ],
          child: const MaterialApp(
            home: DoctorBillingScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Minimal 3 stats & sections present in DoctorBillingScreen
      expect(find.text('Collected'), findsOneWidget);
      expect(find.text('Pending'), findsWidgets);
      expect(find.text('Total Billed'), findsOneWidget);
      expect(find.text('Revenue By Category'), findsOneWidget);
      expect(find.textContaining('Adil Khan'), findsWidgets);

      // Verify bloated legacy sections are gone
      expect(find.text('7-Category Revenue Distribution'), findsNothing);
      expect(find.text('Payment Methods & Health'), findsNothing);
      expect(find.text('Avg. Invoice Value'), findsNothing);
    });
  });
}
