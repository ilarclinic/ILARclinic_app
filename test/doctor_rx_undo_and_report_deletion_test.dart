import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/doctor/data/models/prescription_rx.dart';
import 'package:ilarclinic/doctor/data/repositories/prescriptions_repository.dart';

void main() {
  group('Doctor Prescription Undo Flow Tests', () {
    test('Doctor can send and retract (undo) a prescription', () async {
      final repo = LocalPrescriptionsRepository();
      final rx = PrescriptionRx(
        id: 'rx_test_101',
        visitId: 'visit_test_101',
        patientId: 'patient_001',
        patientName: 'Adil',
        patientPhone: '+919876543210',
        patientAge: '28',
        patientGender: 'Male',
        doctorId: 'ramprasath',
        doctorName: 'Dr. Ramprasath',
        doctorSpecialty: 'Orthopedic Surgeon',
        doctorRegNo: 'TN-MED-1234',
        diagnosis: 'Knee Osteoarthritis',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        status: PrescriptionStatus.draft,
        medicines: const [],
      );

      await repo.savePrescription(rx);

      // 1. Initial draft status
      var fetched = (await repo.getPrescriptions()).first;
      expect(fetched.isSent, isFalse);
      expect(fetched.status, PrescriptionStatus.draft);
      expect(fetched.sentAt, isNull);

      // 2. Doctor sends prescription to patient
      await repo.sendToPatient('rx_test_101');
      fetched = (await repo.getPrescriptions()).first;
      expect(fetched.isSent, isTrue);
      expect(fetched.status, PrescriptionStatus.sent);
      expect(fetched.sentAt, isNotNull);

      // 3. Doctor clicks Undo Send to retract prescription
      await repo.unsendPrescription('rx_test_101');
      fetched = (await repo.getPrescriptions()).first;
      expect(fetched.isSent, isFalse);
      expect(fetched.status, PrescriptionStatus.draft);
      expect(fetched.sentAt, isNull);

      // 4. Verification that retracted prescription is excluded from patient visibility
      final patientVisible = [fetched].where((p) => p.isSent).toList();
      expect(patientVisible, isEmpty);
    });
  });
}
