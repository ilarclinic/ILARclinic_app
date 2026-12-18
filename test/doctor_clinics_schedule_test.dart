import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/data/doctors_data.dart';
import 'package:ilarclinic/core/providers/doctors_schedule_provider.dart';
import 'package:ilarclinic/doctor/data/models/doctor_clinic_rx.dart';
import 'package:ilarclinic/doctor/data/models/doctor_unavailability_rx.dart';
import 'package:ilarclinic/doctor/data/repositories/doctor_clinics_repository.dart';
import 'package:ilarclinic/doctor/providers/doctor_providers.dart';
import 'package:ilarclinic/features/appointments/ui/book_appointment_screen.dart';

void main() {
  group('Mock Schedule Removal Verification', () {
    test('DoctorsData has no hardcoded mock clinics, days, or timings', () {
      expect(DoctorsData.ramprasath.schedule, isEmpty);
      expect(DoctorsData.anuradha.schedule, isEmpty);
    });
  });

  group('ClinicTimeRangeRx Slot Generation & Validation', () {
    test('Generates 30-minute slots for 3 distinct windows (10-1, 2-5, 6-9)', () {
      const morning = ClinicTimeRangeRx(
        startHour: 10,
        startMinute: 0,
        endHour: 13,
        endMinute: 0,
      );
      const afternoon = ClinicTimeRangeRx(
        startHour: 14,
        startMinute: 0,
        endHour: 17,
        endMinute: 0,
      );
      const evening = ClinicTimeRangeRx(
        startHour: 18,
        startMinute: 0,
        endHour: 21,
        endMinute: 0,
      );

      expect(morning.isValid, isTrue);
      expect(morning.periodTitle, 'Morning');
      expect(morning.generateSlots(), [
        '10:00 AM',
        '10:30 AM',
        '11:00 AM',
        '11:30 AM',
        '12:00 PM',
        '12:30 PM',
      ]);

      expect(afternoon.isValid, isTrue);
      expect(afternoon.periodTitle, 'Afternoon');
      expect(afternoon.generateSlots(), [
        '2:00 PM',
        '2:30 PM',
        '3:00 PM',
        '3:30 PM',
        '4:00 PM',
        '4:30 PM',
      ]);

      expect(evening.isValid, isTrue);
      expect(evening.periodTitle, 'Evening');
      expect(evening.generateSlots(), [
        '6:00 PM',
        '6:30 PM',
        '7:00 PM',
        '7:30 PM',
        '8:00 PM',
        '8:30 PM',
      ]);
    });

    test('Detects invalid and overlapping time ranges', () {
      const invalid = ClinicTimeRangeRx(
        startHour: 15,
        startMinute: 0,
        endHour: 13,
        endMinute: 0,
      );
      expect(invalid.isValid, isFalse);
      expect(invalid.generateSlots(), isEmpty);

      const slotA = ClinicTimeRangeRx(
        startHour: 10,
        startMinute: 0,
        endHour: 13,
        endMinute: 0,
      );
      const slotB = ClinicTimeRangeRx(
        startHour: 12,
        startMinute: 30,
        endHour: 15,
        endMinute: 0,
      );
      const slotC = ClinicTimeRangeRx(
        startHour: 14,
        startMinute: 0,
        endHour: 17,
        endMinute: 0,
      );

      expect(slotA.overlapsWith(slotB), isTrue);
      expect(slotA.overlapsWith(slotC), isFalse);
    });
  });

  group('DoctorClinicRx Serialization & Sunday Leave Logic', () {
    test('Sunday leave flag strictly controls weekday 7 inclusion', () {
      final sunLeaveClinic = DoctorClinicRx(
        id: 'c1',
        doctorId: 'ramprasath',
        clinicName: 'Perambur Clinic',
        weekdays: [1, 2, 3, 4, 5, 6, 7],
        isSundayLeave: true,
        timeRanges: const [
          ClinicTimeRangeRx(startHour: 10, startMinute: 0, endHour: 13, endMinute: 0),
        ],
        updatedAt: DateTime(2026, 12, 4),
      );
      expect(sunLeaveClinic.effectiveWeekdays, [1, 2, 3, 4, 5, 6]);
      expect(sunLeaveClinic.daysLabel, 'Mon – Sat (Sun Leave)');

      final sunOpenClinic = sunLeaveClinic.copyWith(isSundayLeave: false);
      expect(sunOpenClinic.effectiveWeekdays, [1, 2, 3, 4, 5, 6, 7]);
      expect(sunOpenClinic.daysLabel, 'Mon – Sun');
    });

    test('toJson and fromJson round-trip cleanly including mapUrl', () {
      final original = DoctorClinicRx(
        id: 'anu_c1',
        doctorId: 'anuradha',
        clinicName: 'Kavarapettai Clinic',
        mapUrl: 'https://maps.app.goo.gl/ilarclinic123',
        weekdays: [1, 3, 5],
        isSundayLeave: true,
        timeRanges: const [
          ClinicTimeRangeRx(startHour: 10, startMinute: 0, endHour: 13, endMinute: 0),
          ClinicTimeRangeRx(startHour: 14, startMinute: 0, endHour: 17, endMinute: 0),
          ClinicTimeRangeRx(startHour: 18, startMinute: 0, endHour: 21, endMinute: 0),
        ],
        isActive: true,
        updatedAt: DateTime(2026, 12, 4, 10, 30),
      );

      final parsed = DoctorClinicRx.fromJson(original.toJson());
      expect(parsed.id, original.id);
      expect(parsed.doctorId, 'anuradha');
      expect(parsed.clinicName, 'Kavarapettai Clinic');
      expect(parsed.mapUrl, 'https://maps.app.goo.gl/ilarclinic123');
      expect(parsed.effectiveWeekdays, [1, 3, 5]);
      expect(parsed.isSundayLeave, isTrue);
      expect(parsed.timeRanges.length, 3);
      expect(parsed.isActive, isTrue);

      final session = parsed.toDoctorSession();
      expect(session.locationName, 'Kavarapettai Clinic');
      expect(session.mapUrl, 'https://maps.app.goo.gl/ilarclinic123');
      expect(session.slotGroups.length, 3);
      expect(session.weekdays, [1, 3, 5]);
    });
  });

  group('Multi-Doctor Clinic Isolation & Live Patient Sync', () {
    test('Both doctors can manage multiple clinics independently and sync to liveDoctorsProvider', () async {
      final repo = LocalDoctorClinicsRepository();

      await repo.saveClinic(DoctorClinicRx(
        id: 'ram_1',
        doctorId: 'ramprasath',
        clinicName: 'Ram Ortho Center',
        weekdays: [1, 2, 3, 4, 5, 6],
        isSundayLeave: true,
        timeRanges: const [
          ClinicTimeRangeRx(startHour: 18, startMinute: 0, endHour: 21, endMinute: 0),
        ],
        updatedAt: DateTime.now(),
      ));

      await repo.saveClinic(DoctorClinicRx(
        id: 'anu_1',
        doctorId: 'anuradha',
        clinicName: 'Anu Women Care 1',
        weekdays: [1, 3, 5],
        isSundayLeave: true,
        timeRanges: const [
          ClinicTimeRangeRx(startHour: 10, startMinute: 0, endHour: 13, endMinute: 0),
        ],
        updatedAt: DateTime.now(),
      ));

      await repo.saveClinic(DoctorClinicRx(
        id: 'anu_2',
        doctorId: 'anuradha',
        clinicName: 'Anu Women Care 2',
        weekdays: [2, 4, 6],
        isSundayLeave: false,
        timeRanges: const [
          ClinicTimeRangeRx(startHour: 14, startMinute: 0, endHour: 17, endMinute: 0),
        ],
        updatedAt: DateTime.now(),
      ));

      final container = ProviderContainer(
        overrides: [
          doctorClinicsRepositoryProvider.overrideWithValue(repo),
        ],
      );
      addTearDown(container.dispose);

      // Wait for stream emission
      await container.read(allDoctorsClinicsStreamProvider.future);
      final liveDocs = container.read(liveDoctorsProvider);

      final ram = liveDocs.firstWhere((d) => d.id == 'ramprasath');
      final anu = liveDocs.firstWhere((d) => d.id == 'anuradha');

      expect(ram.schedule.length, 1);
      expect(ram.schedule.first.locationName, 'Ram Ortho Center');

      expect(anu.schedule.length, 2);
      expect(anu.schedule.map((s) => s.locationName), containsAll([
        'Anu Women Care 1',
        'Anu Women Care 2',
      ]));
    });

    testWidgets('BookAppointmentScreen renders 3-slot clinic schedule on narrow screen without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = LocalDoctorClinicsRepository();
      await repo.saveClinic(DoctorClinicRx(
        id: 'ram_long',
        doctorId: 'ramprasath',
        clinicName: 'ILAR Clinic – Perambur (BB Road)',
        address: '106, BB Rd, Perambur, Chennai',
        weekdays: [1, 2, 3, 4, 5, 6],
        isSundayLeave: true,
        timeRanges: const [
          ClinicTimeRangeRx(startHour: 10, startMinute: 0, endHour: 13, endMinute: 0),
          ClinicTimeRangeRx(startHour: 14, startMinute: 0, endHour: 17, endMinute: 0),
          ClinicTimeRangeRx(startHour: 18, startMinute: 0, endHour: 21, endMinute: 0),
        ],
        updatedAt: DateTime.now(),
      ));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            doctorClinicsRepositoryProvider.overrideWithValue(repo),
            doctorUnavailabilityByDocIdProvider('ramprasath').overrideWith(
              (ref) => Stream.value(<DoctorUnavailabilityRx>[]),
            ),
          ],
          child: const MaterialApp(
            home: BookAppointmentScreen(initialDoctorId: 'ramprasath'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ILAR Clinic – Perambur (BB Road)'), findsOneWidget);
      expect(find.text('Mon – Sat (Sun Leave)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
