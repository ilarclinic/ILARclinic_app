import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ilarclinic/core/models/notification_item_rx.dart';
import 'package:ilarclinic/core/providers/live_notifications_provider.dart';
import 'package:ilarclinic/receptionist/data/models/bill_rx.dart';
import 'package:ilarclinic/receptionist/data/models/clinic_config_rx.dart';
import 'package:ilarclinic/receptionist/data/models/staff_rx.dart';
import 'package:ilarclinic/receptionist/data/models/visit_rx.dart';
import 'package:ilarclinic/receptionist/data/repositories/bills_repository.dart';
import 'package:ilarclinic/receptionist/data/repositories/patients_repository.dart';
import 'package:ilarclinic/receptionist/data/repositories/surgeries_repository.dart';
import 'package:ilarclinic/receptionist/data/repositories/visits_repository.dart';
import 'package:ilarclinic/receptionist/providers/receptionist_providers.dart';
import 'package:ilarclinic/receptionist/ui/billing/billing_screen.dart';
import 'package:ilarclinic/receptionist/ui/new_patient/new_patient_screen.dart';
import 'package:ilarclinic/receptionist/ui/notifications/receptionist_notifications_screen.dart';
import 'package:ilarclinic/receptionist/ui/profile/receptionist_profile_screen.dart';
import 'package:ilarclinic/receptionist/ui/queue/queue_screen.dart';
import 'package:ilarclinic/receptionist/ui/surgeries/surgeries_screen.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final now = DateTime.now();
  final todayStr =
      '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

  final sampleVisit = VisitRx(
    id: 'visit_1',
    patientId: 'pat_1',
    patientName: 'Ananya',
    phone: '+919876543210',
    ageLabel: '28 yrs',
    gender: 'Female',
    doctorId: 'anuradha',
    doctorName: 'L. V. Anuradha',
    date: todayStr,
    source: VisitSource.online,
    slotStart: now,
    tokenNo: 1,
    status: VisitStatus.booked,
    createdBy: 'patient_app',
    createdAt: now,
    updatedAt: now,
  );

  final sampleBill = BillRx(
    id: 'BILL-101',
    visitId: 'visit_1',
    patientId: 'pat_1',
    patientName: 'Ananya',
    patientPhone: '+919876543210',
    doctorName: 'L. V. Anuradha',
    doctorSpecialty: 'Obstetrics & Gynecology',
    date: todayStr,
    items: const [
      BillLineItem(
        id: '1',
        name: 'Consultation',
        category: BillCategory.consultation,
        amount: 600,
      ),
    ],
    totalAmount: 600,
    paymentStatus: PaymentStatus.pending,
    createdAt: now,
  );

  List<Override> buildOverrides() => [
        patientsRepositoryProvider.overrideWithValue(InMemoryPatientsRepository()),
        visitsRepositoryProvider.overrideWithValue(InMemoryVisitsRepository()),
        billsRepositoryProvider.overrideWithValue(InMemoryBillsRepository()),
        surgeriesRepositoryProvider
            .overrideWithValue(InMemorySurgeriesRepository()),
        patientsStreamProvider.overrideWith((ref) => Stream.value(const [])),
        visitsStreamProvider.overrideWith((ref) => Stream.value([sampleVisit])),
        billsStreamProvider.overrideWith((ref) => Stream.value([sampleBill])),
        surgeriesStreamProvider.overrideWith((ref) => Stream.value(const [])),
        clinicConfigStreamProvider
            .overrideWith((ref) => Stream.value(const ClinicConfig())),
        staffStreamProvider.overrideWith(
          (ref) => Stream.value(
            const StaffRx(
              id: 'recp_1',
              name: 'Priya',
              phone: '+919840011223',
              role: 'Receptionist',
            ),
          ),
        ),
        liveNotificationsStreamProvider.overrideWith(
          (ref) => Stream.value(const <NotificationItemRx>[]),
        ),
      ];

  for (final viewport in [
    (name: 'Mobile 360x780', size: const Size(360, 780)),
    (name: 'Desktop 1280x800', size: const Size(1280, 800)),
  ]) {
    testWidgets(
      'All 6 Receptionist screens render with zero overflow on ${viewport.name}',
      (tester) async {
        tester.view.physicalSize = viewport.size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final screens = <Widget>[
          const NewPatientScreen(),
          const QueueScreen(),
          const BillingScreen(),
          const SurgeriesScreen(),
          const ReceptionistNotificationsScreen(),
          const ReceptionistProfileScreen(),
        ];

        for (final screen in screens) {
          await tester.pumpWidget(
            ProviderScope(
              overrides: buildOverrides(),
              child: MaterialApp(
                home: Scaffold(body: screen),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Layout/overflow error on ${screen.runtimeType} at ${viewport.name}',
          );
        }
      },
    );
  }
}
