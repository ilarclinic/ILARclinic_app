import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ilarclinic/core/data/doctors_data.dart';
import 'package:ilarclinic/core/models/appointment_model.dart';
import 'package:ilarclinic/core/models/notification_item_rx.dart';
import 'package:ilarclinic/core/repositories/firestore_notifications_repository.dart';
import 'package:ilarclinic/core/services/brevo_email_service.dart';
import 'package:ilarclinic/doctor/data/models/medicine_rx.dart';
import 'package:ilarclinic/doctor/data/repositories/firestore_medicines_repository.dart';
import 'package:ilarclinic/receptionist/data/models/bill_rx.dart';

void main() {
  tearDown(() {
    BrevoEmailService.resetTestConfig();
    FirestoreMedicinesRepository.resetStockAlertDedupForTest();
  });

  group('BrevoEmailService Proxy & Templates Tests', () {
    test('routes cancellation, unavailability, billing, and stock alerts to ilarclinic@gmail.com', () async {
      final captured = <Map<String, dynamic>>[];

      BrevoEmailService.configureForTest(
        client: MockClient((request) async {
          captured.add(jsonDecode(request.body) as Map<String, dynamic>);
          return http.Response(jsonEncode({'success': true}), 200);
        }),
      );

      final apt = Appointment(
        id: 'apt_1',
        bookingRef: 'ILAR-101',
        patientName: 'Adil',
        patientPhone: '9898989898',
        doctor: DoctorsData.ramprasath,
        locationName: 'Main Clinic',
        locationAddress: 'Coimbatore',
        dateTime: DateTime(2026, 12, 10, 10, 30),
        status: AppointmentStatus.cancelled,
      );

      expect(
        await BrevoEmailService.sendCancellationAlert(
          appointment: apt,
          reason: 'Personal emergency',
          cancelledBy: 'Patient',
        ),
        isTrue,
      );

      expect(
        await BrevoEmailService.sendDoctorUnavailableAlert(
          doctorName: 'Dr. D. R. Ramprasath',
          dates: const ['2026-12-12'],
          reason: 'Conference',
          affectedAppointmentsCount: 2,
        ),
        isTrue,
      );

      final bill = BillRx(
        id: 'BILL-2026-001',
        patientId: 'pat_1',
        patientName: 'Adil',
        patientPhone: '9898989898',
        doctorName: 'Dr. D. R. Ramprasath',
        doctorSpecialty: 'Orthopaedics',
        date: '2026-12-09',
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
        createdAt: DateTime(2026, 12, 9),
      );

      expect(
        await BrevoEmailService.sendBillingAlert(
          bill: bill,
          eventTitle: 'Payment Received',
        ),
        isTrue,
      );

      expect(
        await BrevoEmailService.sendPharmacyStockAlert(
          medicineName: 'Dolo 650',
          genericName: 'Paracetamol',
          strength: '650mg',
          form: 'Tablet',
          currentStock: 0,
          lowStockThreshold: 20,
        ),
        isTrue,
      );

      expect(captured.length, 4);
      for (final payload in captured) {
        expect(payload['toEmail'], 'ilarclinic@gmail.com');
      }
      expect(captured[0]['subject'], contains('Cancelled Booking'));
      expect(captured[1]['subject'], contains('Doctor Unavailable'));
      expect(captured[2]['subject'], contains('Payment Received'));
      expect(captured[3]['subject'], contains('OUT OF STOCK'));
    });
  });

  group('Pharmacy Stock Alert Deduplication Tests', () {
    test('sends email on low/out-of-stock and deduplicates same-day repeats', () async {
      final subjects = <String>[];
      BrevoEmailService.configureForTest(
        interceptor: ({
          required String subject,
          required String htmlBody,
          required String recipientName,
        }) async {
          subjects.add(subject);
          return true;
        },
      );

      const med = MedicineRx(
        id: 'med_1',
        brandName: 'Augmentin 625',
        genericName: 'Amoxicillin + Clavulanic Acid',
        form: 'Tablet',
        strength: '625mg',
        specialty: 'general',
        quantityInStock: 50,
        lowStockThreshold: 20,
      );

      // Healthy stock -> no alert
      await FirestoreMedicinesRepository.checkAndNotifyStock(med, 30);
      expect(subjects, isEmpty);

      // Low stock -> 1 alert
      await FirestoreMedicinesRepository.checkAndNotifyStock(med, 10);
      await FirestoreMedicinesRepository.checkAndNotifyStock(med, 8);
      expect(subjects.length, 1);
      expect(subjects.first, contains('LOW STOCK'));

      // Drops to 0 -> 1 OUT OF STOCK alert
      await FirestoreMedicinesRepository.checkAndNotifyStock(med, 0);
      await FirestoreMedicinesRepository.checkAndNotifyStock(med, 0);
      expect(subjects.length, 2);
      expect(subjects.last, contains('OUT OF STOCK'));
    });
  });

  group('Patient Broadcast & Role Isolation Notification Tests', () {
    test('patients receive doctor_unavailable broadcast but never staff alerts', () {
      final items = [
        NotificationItemRx(
          id: 'n1',
          recipientRole: 'patient',
          recipientId: 'all',
          title: 'Dr. Ramprasath Unavailable',
          message: 'OPD closed on 2026-12-12',
          type: 'doctor_unavailable',
          createdAt: DateTime(2026, 12, 9, 10, 0),
        ),
        NotificationItemRx(
          id: 'n2',
          recipientRole: 'receptionist',
          recipientId: 'receptionist',
          title: 'Receptionist Alert',
          message: 'Internal desk alert',
          type: 'doctor_unavailable',
          createdAt: DateTime(2026, 12, 9, 10, 1),
        ),
      ];

      final patientVisible = NotificationsRepository.filterNotificationsForRecipient(
        items: items,
        role: 'patient',
        recipientId: '9898989898',
      );
      expect(patientVisible.map((n) => n.id), ['n1']);

      final recepVisible = NotificationsRepository.filterNotificationsForRecipient(
        items: items,
        role: 'receptionist',
        recipientId: 'receptionist',
      );
      expect(recepVisible.map((n) => n.id), ['n2']);
    });
  });
}
