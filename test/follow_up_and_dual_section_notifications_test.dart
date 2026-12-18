import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/routing/notification_route_resolver.dart';
import 'package:ilarclinic/receptionist/data/models/bill_rx.dart';

void main() {
  group('Follow-Up Reminder & Multi-Role Notification Routing Tests', () {
    test('Follow-up reminder 1-day advance offset calculation', () {
      final followUpDate = DateTime(2026, 11, 20, 10, 0);
      final reminderDate = followUpDate.subtract(const Duration(days: 1));

      expect(reminderDate.year, 2026);
      expect(reminderDate.month, 11);
      expect(reminderDate.day, 19);
      expect(reminderDate.hour, 10);
    });

    test('NotificationRouteResolver: Doctor receives follow-up reminder and routes to patient profile', () {
      final route = NotificationRouteResolver.resolve(
        currentRole: 'doctor',
        notifType: 'follow_up_reminder_doctor',
        rawActionRoute: '/doctor/patients/9876543210',
        data: {'patientPhone': '9876543210'},
      );

      expect(route, '/doctor/patients/9876543210');
    });

    test('NotificationRouteResolver: Receptionist receives follow-up reminder and routes to queue', () {
      final route = NotificationRouteResolver.resolve(
        currentRole: 'receptionist',
        notifType: 'follow_up_reminder_receptionist',
        rawActionRoute: '/receptionist/queue',
      );

      expect(route, '/receptionist/queue');
    });

    test('NotificationRouteResolver: Patient receives follow-up reminder and NEVER routes to doctor side', () {
      final route = NotificationRouteResolver.resolve(
        currentRole: 'patient',
        notifType: 'follow_up_reminder_patient',
        rawActionRoute: '/doctor/patients/9876543210', // Attempted doctor breach
        data: {'appointmentId': 'ICA1005'},
      );

      expect(route, '/appointments/ICA1005');
      expect(route.startsWith('/doctor'), isFalse);
    });

    test('NotificationRouteResolver: Patient cannot access receptionist billing or queue', () {
      final routeQueue = NotificationRouteResolver.resolve(
        currentRole: 'patient',
        notifType: 'bell_call',
        rawActionRoute: '/receptionist/queue',
      );
      expect(routeQueue.startsWith('/receptionist'), isFalse);
      expect(routeQueue, '/home');

      final routeBilling = NotificationRouteResolver.resolve(
        currentRole: 'patient',
        notifType: 'bill_created',
        rawActionRoute: '/receptionist/billing',
      );
      expect(routeBilling.startsWith('/receptionist'), isFalse);
      expect(routeBilling, '/records?tab=1');
    });

    test('NotificationRouteResolver: Receptionist cannot access doctor side', () {
      final route = NotificationRouteResolver.resolve(
        currentRole: 'receptionist',
        notifType: 'consultation_completed',
        rawActionRoute: '/doctor/appointments',
      );
      expect(route.startsWith('/doctor'), isFalse);
      expect(route, '/receptionist/queue');
    });
  });

  group('Bill Categorization & Patient Details Filtering Tests', () {
    test('Correctly segregates Rx consultation bills from custom/procedure bills', () {
      final rxBill = BillRx(
        id: 'bill_rx_001',
        patientId: 'patient_123',
        patientName: 'Adil Khan',
        patientPhone: '+91 98765 43210',
        doctorName: 'Dr. Ramprasath',
        doctorSpecialty: 'Orthopaedics',
        date: '2026-11-18',
        items: const [
          BillLineItem(
            id: 'item_1',
            category: BillCategory.consultation,
            name: 'Consultation Fee (Dr. Ramprasath)',
            amount: 500,
          ),
        ],
        totalAmount: 500,
        paymentStatus: PaymentStatus.paid,
        paymentMethod: PaymentMethod.cash,
        createdAt: DateTime.now(),
        prescriptionId: 'rx_999',
        billSource: 'rx_generated',
      );

      final customBill = BillRx(
        id: 'bill_custom_002',
        patientId: 'patient_123',
        patientName: 'Adil Khan',
        patientPhone: '+91 98765 43210',
        doctorName: 'Dr. Ramprasath',
        doctorSpecialty: 'Orthopaedics',
        date: '2026-11-18',
        items: const [
          BillLineItem(
            id: 'item_2',
            category: BillCategory.procedure,
            name: 'Intra-articular Knee Injection',
            amount: 2500,
          ),
        ],
        totalAmount: 2500,
        paymentStatus: PaymentStatus.paid,
        paymentMethod: PaymentMethod.upi,
        createdAt: DateTime.now(),
        prescriptionId: null,
        billSource: 'doctor_manual',
      );

      final allBills = [rxBill, customBill];

      final rxConsultationBills = allBills
          .where((b) => b.billSource == 'rx_generated' || b.prescriptionId != null)
          .toList();
      final customProcedureBills = allBills
          .where((b) => b.billSource != 'rx_generated' && b.prescriptionId == null)
          .toList();

      expect(rxConsultationBills.length, 1);
      expect(rxConsultationBills.first.id, 'bill_rx_001');
      expect(customProcedureBills.length, 1);
      expect(customProcedureBills.first.id, 'bill_custom_002');
    });

    test('Patient Bills Phone Matching normalizes spaces, country code and formatting', () {
      final bills = [
        BillRx(
          id: 'b1',
          patientId: 'doc_pt_1',
          patientName: 'Test Patient',
          patientPhone: '+91 98765 43210',
          doctorName: 'Dr. Ramprasath',
          doctorSpecialty: 'Orthopaedics',
          date: '2026-11-18',
          items: const [],
          totalAmount: 100,
          paymentStatus: PaymentStatus.paid,
          createdAt: DateTime.now(),
        ),
      ];

      final searchPhone = '9876543210';
      final cleanSearch = searchPhone.replaceAll(RegExp(r'[^0-9]'), '');

      final matched = bills.where((b) {
        final bPhoneClean = b.patientPhone.replaceAll(RegExp(r'[^0-9]'), '');
        return (cleanSearch.isNotEmpty && bPhoneClean.endsWith(cleanSearch.length >= 10 ? cleanSearch.substring(cleanSearch.length - 10) : cleanSearch));
      }).toList();

      expect(matched.length, 1);
      expect(matched.first.id, 'b1');
    });

    test('Patient with PAT- timestamp ID matches bill via phone without digit collision', () {
      final bills = [
        BillRx(
          id: 'BILL-20261118-001',
          patientId: '+919876543210',
          patientName: 'Karthik Raja',
          patientPhone: '+919876543210',
          doctorName: 'Dr. Ramprasath',
          doctorSpecialty: 'Orthopaedics',
          date: '2026-11-18',
          items: const [BillLineItem(id: 'i1', category: BillCategory.consultation, name: 'Consultation', amount: 600)],
          totalAmount: 600,
          paymentStatus: PaymentStatus.pending,
          createdAt: DateTime.now(),
        ),
      ];

      // Simulated patient with PAT- ID and actual phone
      const patientId = 'PAT-1731912345678';
      const patientPhone = '+919876543210';
      const patientName = 'Karthik Raja';

      final cleanPatientPhone = patientPhone.replaceAll(RegExp(r'[^0-9]'), '');
      final pPhone10 = cleanPatientPhone.length >= 10
          ? cleanPatientPhone.substring(cleanPatientPhone.length - 10)
          : cleanPatientPhone;

      final matched = bills.where((b) {
        if (b.patientId == patientId) return true;
        final bPhoneClean = b.patientPhone.replaceAll(RegExp(r'[^0-9]'), '');
        final bPhone10 = bPhoneClean.length >= 10
            ? bPhoneClean.substring(bPhoneClean.length - 10)
            : bPhoneClean;
        if (pPhone10.isNotEmpty && bPhone10 == pPhone10) return true;
        if (b.patientName.toLowerCase() == patientName.toLowerCase()) return true;
        return false;
      }).toList();

      expect(matched.length, 1);
      expect(matched.first.id, 'BILL-20261118-001');
      expect(matched.first.totalAmount, 600);
    });

    test('BillRx.fromJson safely parses untyped nested maps from Cloud Firestore', () {
      final rawFirestoreData = <String, dynamic>{
        'id': 'BILL-20261118-002',
        'patientId': 'PAT-999',
        'patientName': 'Suresh',
        'patientPhone': '9876500000',
        'doctorName': 'Dr. Anuradha',
        'doctorSpecialty': 'Obstetrics',
        'date': '2026-11-18',
        'items': <dynamic>[
          <dynamic, dynamic>{
            'id': 'item_1',
            'category': 'consultation',
            'name': 'Antenatal Checkup',
            'amount': 500,
            'isCustom': false,
          },
          <Object?, Object?>{
            'id': 'item_2',
            'category': 'xray',
            'name': 'Ultrasound Scan',
            'amount': 1500,
            'isCustom': true,
          },
        ],
        'totalAmount': 2000,
        'paymentStatus': 'pending',
        'createdAt': '2026-11-18T10:00:00.000',
      };

      final parsedBill = BillRx.fromJson(rawFirestoreData);

      expect(parsedBill.id, 'BILL-20261118-002');
      expect(parsedBill.items.length, 2);
      expect(parsedBill.items[0].name, 'Antenatal Checkup');
      expect(parsedBill.items[0].amount, 500.0);
      expect(parsedBill.items[1].name, 'Ultrasound Scan');
      expect(parsedBill.items[1].amount, 1500.0);
      expect(parsedBill.totalAmount, 2000.0);
    });
  });
}
