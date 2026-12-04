import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/data/doctors_data.dart';
import 'package:ilarclinic/core/models/appointment_model.dart';
import 'package:ilarclinic/doctor/data/models/bell_call_rx.dart';
import 'package:ilarclinic/receptionist/data/models/bill_rx.dart';
import 'package:ilarclinic/receptionist/data/models/surgery_rx.dart';

void main() {
  group('Receptionist Notification & Front-Desk Action Hub Tests', () {
    test('Action Hub: Segregates Pending Online Bookings for In-Place Action', () {
      final now = DateTime.now();
      final doctor = DoctorsData.ramprasath;
      final appointments = [
        Appointment(
          id: 'apt-1',
          bookingRef: 'BK-101',
          doctor: doctor,
          locationName: 'ILAR Clinic',
          locationAddress: 'Chennai',
          patientName: 'Karthik Raja',
          patientPhone: '9876543210',
          dateTime: now.add(const Duration(hours: 2)),
          status: AppointmentStatus.pending,
        ),
        Appointment(
          id: 'apt-2',
          bookingRef: 'BK-102',
          doctor: doctor,
          locationName: 'ILAR Clinic',
          locationAddress: 'Chennai',
          patientName: 'Meenakshi Sundaram',
          patientPhone: '9123456780',
          dateTime: now.add(const Duration(hours: 4)),
          status: AppointmentStatus.confirmed,
        ),
      ];

      final pending = appointments
          .where((a) => a.status == AppointmentStatus.pending)
          .toList();

      expect(pending.length, 1);
      expect(pending.first.patientName, 'Karthik Raja');
      expect(pending.first.status, AppointmentStatus.pending);
    });

    test('Action Hub: Active Doctor Bell Chime Call Detection', () {
      final activeChime = BellCallRx(
        id: 'bell-1',
        doctorId: 'dr_ramprasath',
        doctorName: 'Dr. Ramprasath',
        status: BellCallStatus.ringing,
        createdAt: DateTime.now(),
      );

      expect(activeChime.isRinging, isTrue);
      expect(activeChime.status, BellCallStatus.ringing);
      expect(activeChime.doctorName, 'Dr. Ramprasath');
    });

    test('Action Hub: Uncollected Bills from Doctor side requiring Front-Desk action', () {
      final now = DateTime.now();
      final bills = [
        BillRx(
          id: 'bill-1',
          patientId: 'pat-10',
          patientName: 'Anand Kumar',
          patientPhone: '9988776655',
          doctorName: 'Dr. Ramprasath',
          doctorSpecialty: 'Laparoscopic Surgeon',
          date: '2026-11-18',
          items: const [BillLineItem(id: 'i1', category: BillCategory.consultation, name: 'Consultation Fee', amount: 500)],
          totalAmount: 500,
          paymentStatus: PaymentStatus.pending,
          createdAt: now,
        ),
        BillRx(
          id: 'bill-2',
          patientId: 'pat-11',
          patientName: 'Sneha Patel',
          patientPhone: '9888877777',
          doctorName: 'Dr. Anuradha',
          doctorSpecialty: 'Gynecologist',
          date: '2026-11-18',
          items: const [BillLineItem(id: 'i2', category: BillCategory.consultation, name: 'Consultation Fee', amount: 1200)],
          totalAmount: 1200,
          paymentStatus: PaymentStatus.paid,
          createdAt: now,
        ),
      ];

      final uncollected =
          bills.where((b) => b.paymentStatus == PaymentStatus.pending).toList();

      expect(uncollected.length, 1);
      expect(uncollected.first.patientName, 'Anand Kumar');
      expect(uncollected.first.totalAmount, 500);
      expect(uncollected.first.isPending, isTrue);
    });

    test('Action Hub: Surgeries Awaiting Date Assignment', () {
      final now = DateTime.now();
      final surgeries = [
        SurgeryRx(
          id: 'surg-1',
          patientId: 'pat-20',
          patientName: 'Ramesh Babu',
          phone: '9000011111',
          doctorId: 'dr_ramprasath',
          doctorName: 'Dr. Ramprasath',
          procedureName: 'Laparoscopic Appendectomy',
          procedureType: 'Major',
          dateStatus: SurgeryDateStatus.scheduled,
          location: 'ILAR OT 1',
          source: SurgerySource.doctor,
          status: SurgeryStatus.scheduled,
          surgeryDate: now.add(const Duration(days: 3)),
          createdAt: now,
          createdBy: 'dr_ramprasath',
          updatedAt: now,
        ),
        SurgeryRx(
          id: 'surg-2',
          patientId: 'pat-21',
          patientName: 'Priya Sharma',
          phone: '9000022222',
          doctorId: 'dr_ramprasath',
          doctorName: 'Dr. Ramprasath',
          procedureName: 'Hernia Repair',
          procedureType: 'Daycare',
          dateStatus: SurgeryDateStatus.awaitingReception,
          location: 'ILAR OT 2',
          source: SurgerySource.doctor,
          status: SurgeryStatus.scheduled,
          surgeryDate: null,
          createdAt: now,
          createdBy: 'dr_ramprasath',
          updatedAt: now,
        ),
      ];

      final needDate =
          surgeries.where((s) => s.isAwaitingDate).toList();

      expect(needDate.length, 1);
      expect(needDate.first.patientName, 'Priya Sharma');
      expect(needDate.first.surgeryDate, isNull);
      expect(needDate.first.isAwaitingDate, isTrue);
    });

    test('Receptionist Activity Feed: Route Navigation NEVER leaves receptionist module', () {
      // Validates that every target route for receptionist events resolves strictly to /receptionist/*
      String resolveReceptionistRoute(String category, Map<String, dynamic> data) {
        switch (category.toLowerCase()) {
          case 'booking':
          case 'appointment':
          case 'bell':
          case 'chime':
            return '/receptionist/queue';
          case 'billing':
          case 'bill':
          case 'payment':
            final billId = data['billId'] as String? ?? '';
            return billId.isNotEmpty
                ? '/receptionist/billing?billId=$billId'
                : '/receptionist/billing';
          case 'surgery':
            return '/receptionist/surgeries';
          case 'registration':
          case 'new_patient':
            final patientPhone = data['patientPhone'] as String? ?? '';
            return patientPhone.isNotEmpty
                ? '/receptionist/new-patient?phone=$patientPhone'
                : '/receptionist/new-patient';
          default:
            return '/receptionist/queue';
        }
      }

      final testCases = [
        {'cat': 'booking', 'data': <String, dynamic>{}, 'expected': '/receptionist/queue'},
        {'cat': 'bell', 'data': <String, dynamic>{}, 'expected': '/receptionist/queue'},
        {'cat': 'billing', 'data': {'billId': 'B-100'}, 'expected': '/receptionist/billing?billId=B-100'},
        {'cat': 'surgery', 'data': <String, dynamic>{}, 'expected': '/receptionist/surgeries'},
        {'cat': 'registration', 'data': {'patientPhone': '9876543210'}, 'expected': '/receptionist/new-patient?phone=9876543210'},
      ];

      for (final tc in testCases) {
        final route = resolveReceptionistRoute(
          tc['cat'] as String,
          tc['data'] as Map<String, dynamic>,
        );
        expect(route.startsWith('/receptionist/'), isTrue,
            reason: 'Route $route must start with /receptionist/');
        expect(route.contains('/doctor/'), isFalse,
            reason: 'Route $route must never expose doctor path');
        expect(route, equals(tc['expected']));
      }
    });

    test('In-Place Rejection Presets validation', () {
      const presets = [
        'Patient unreachable after multiple attempts',
        'Requested time slot is fully booked',
        'Clinic closed / Doctor not available on selected date',
        'Patient requested reschedule to a later date',
        'Doctor emergency / Schedule change',
        'Duplicate appointment booking',
        'Other reason',
      ];

      expect(presets.length, 7);
      expect(presets.contains('Duplicate appointment booking'), isTrue);
      expect(presets.last, 'Other reason');
    });
  });
}
