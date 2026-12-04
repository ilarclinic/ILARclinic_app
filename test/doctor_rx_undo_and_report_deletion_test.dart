import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/models/record_model.dart';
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

  group('Patient Report 5-Minute Deletion Gate & Uploader Tag Tests', () {
    test('Patient can delete report within 5 minutes of upload', () {
      final now = DateTime.now();
      final recentReport = MedicalReport(
        id: 'rep_recent_01',
        name: 'Blood Test Results',
        extension: 'pdf',
        uploadedAt: now.subtract(const Duration(minutes: 2)), // 2 mins ago
        fileSizeBytes: 204800,
        localPath: '/tmp/blood_test.pdf',
        doctorId: 'anuradha',
        doctorName: 'Dr. Anuradha',
        uploadedByRole: 'patient',
        uploadedByName: 'Adil',
        uploadedById: '+919876543210',
      );

      expect(recentReport.canDeleteBy('patient', now: now), isTrue);
      expect(recentReport.remainingDeleteSeconds(now: now), inInclusiveRange(170, 190));
    });

    test('Patient CANNOT delete report after 5 minutes, but Doctor CAN', () {
      final now = DateTime.now();
      final expiredReport = MedicalReport(
        id: 'rep_expired_01',
        name: 'X-Ray Pelvis',
        extension: 'jpg',
        uploadedAt: now.subtract(const Duration(minutes: 6)), // 6 mins ago
        fileSizeBytes: 1048576,
        localPath: '/tmp/xray.jpg',
        doctorId: 'ramprasath',
        doctorName: 'Dr. Ramprasath',
        uploadedByRole: 'patient',
        uploadedByName: 'Adil',
        uploadedById: '+919876543210',
      );

      // Patient gate: locked after 5 mins
      expect(expiredReport.canDeleteBy('patient', now: now), isFalse);
      expect(expiredReport.remainingDeleteSeconds(now: now), 0);

      // Doctor gate: unconditionally permitted at any time
      expect(expiredReport.canDeleteBy('doctor', now: now), isTrue);
      expect(expiredReport.canDeleteBy('admin', now: now), isTrue);
    });

    test('MedicalReport uploader identity and doctor selection JSON serialization', () {
      final original = MedicalReport(
        id: 'rep_json_test_01',
        name: 'Clinical Wound Photo',
        extension: 'jpg',
        uploadedAt: DateTime(2026, 11, 24, 15, 30),
        fileSizeBytes: 524288,
        localPath: '/cache/wound.jpg',
        doctorId: 'ramprasath',
        doctorName: 'Dr. Ramprasath',
        uploadedByRole: 'doctor',
        uploadedByName: 'Dr. Ramprasath',
        uploadedById: 'ramprasath',
      );

      final json = original.toJson();
      expect(json['uploadedByRole'], 'doctor');
      expect(json['uploadedByName'], 'Dr. Ramprasath');
      expect(json['uploadedById'], 'ramprasath');
      expect(json['doctorId'], 'ramprasath');
      expect(json['doctorName'], 'Dr. Ramprasath');

      final reconstructed = MedicalReport.fromJson(json);
      expect(reconstructed.uploadedByRole, 'doctor');
      expect(reconstructed.uploadedByName, 'Dr. Ramprasath');
      expect(reconstructed.uploadedById, 'ramprasath');
      expect(reconstructed.doctorId, 'ramprasath');
      expect(reconstructed.doctorName, 'Dr. Ramprasath');
      expect(reconstructed.isVisibleToDoctor('ramprasath'), isTrue);
      expect(reconstructed.isVisibleToDoctor('anuradha'), isFalse);
    });
  });
}
