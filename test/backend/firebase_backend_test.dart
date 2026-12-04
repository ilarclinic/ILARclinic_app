import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/models/record_model.dart';
import 'package:ilarclinic/core/providers/session_provider.dart';
import 'package:ilarclinic/core/services/firestore_collections.dart';
import 'package:ilarclinic/core/utils/otp_validator.dart';
import 'package:ilarclinic/core/utils/secret_hasher.dart';
import 'package:ilarclinic/doctor/data/models/bell_call_rx.dart';
import 'package:ilarclinic/doctor/data/models/medicine_rx.dart';
import 'package:ilarclinic/doctor/data/models/prescription_rx.dart';
import 'package:ilarclinic/features/backend/auth_service.dart';
import 'package:ilarclinic/receptionist/data/models/bill_rx.dart';
import 'package:ilarclinic/receptionist/data/models/patient_rx.dart';
import 'package:ilarclinic/receptionist/data/models/surgery_rx.dart';
import 'package:ilarclinic/receptionist/data/models/visit_rx.dart';
import 'package:ilarclinic/receptionist/data/repositories/patients_repository.dart';

void main() {
  group('Firestore Collection Constants & Auth Service', () {
    test('Firestore collection names are properly defined', () {
      expect(FirestoreCollections.users, 'users');
      expect(FirestoreCollections.staff, 'staff');
      expect(FirestoreCollections.patients, 'patients');
      expect(FirestoreCollections.visits, 'visits');
      expect(FirestoreCollections.prescriptions, 'prescriptions');
      expect(FirestoreCollections.medicines, 'medicines');
      expect(FirestoreCollections.bills, 'bills');
      expect(FirestoreCollections.surgeries, 'surgeries');
      expect(FirestoreCollections.appointments, 'appointments');
      expect(FirestoreCollections.bellCalls, 'bell_calls');
    });

    test('AuthService normalizes phone numbers correctly', () {
      expect(AuthService.normalizePhone('9876543210'), '+919876543210');
      expect(AuthService.normalizePhone('+919876543210'), '+919876543210');
      expect(AuthService.normalizePhone('919876543210'), '+919876543210');
    });

    test('AuthService contains known staff phone numbers', () {
      final phones = AuthService.defaultStaff.map((s) => s['phone']).toList();
      expect(phones.contains('+919360769576'), isTrue); // Admin
      expect(phones.contains('+919090909090'), isTrue); // Receptionist 1
      expect(phones.contains('+912222222222'), isTrue); // Receptionist 2
      expect(phones.contains('+919999999999'), isTrue); // Dr. Ramprasath
      expect(phones.contains('+918888888888'), isTrue); // Dr. Anuradha
    });
  });

  group('Prescription Serialization Tests', () {
    test('PrescriptionRx converts to and from Json seamlessly', () {
      final now = DateTime.now();
      final rx = PrescriptionRx(
        id: 'RX-TEST-001',
        visitId: 'VISIT-TEST-001',
        patientId: 'PAT-TEST-001',
        patientName: 'Ravi Kumar',
        patientPhone: '+919876543210',
        patientGender: 'male',
        doctorId: 'ramprasath',
        doctorName: 'Dr. D. R. Ramprasath',
        doctorSpecialty: 'Orthopaedics',
        doctorRegNo: 'TN-78945',
        diagnosis: 'Knee Osteoarthritis',
        medicalHistory: 'Type 2 Diabetes, HTN',
        surgicalHistory: 'Right Knee Arthroscopy 2021',
        familyHistory: 'CAD in father',
        obstetricHistory: 'G1 P0 L0 A0',
        medicines: [
          const PrescribedMedicineRx(
            id: 'med_001',
            drugName: 'Zerodol-SP',
            dosage: '1 tab',
            frequency: '1-0-1',
            duration: '5 days',
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );

      final json = rx.toJson();
      expect(json['id'], 'RX-TEST-001');
      expect(json['diagnosis'], 'Knee Osteoarthritis');
      expect((json['medicines'] as List).length, 1);

      final restored = PrescriptionRx.fromJson(json);
      expect(restored.id, rx.id);
      expect(restored.diagnosis, rx.diagnosis);
      expect(restored.medicalHistory, 'Type 2 Diabetes, HTN');
      expect(restored.surgicalHistory, 'Right Knee Arthroscopy 2021');
      expect(restored.familyHistory, 'CAD in father');
      expect(restored.obstetricHistory, 'G1 P0 L0 A0');
      expect(restored.medicines.first.drugName, 'Zerodol-SP');
    });
  });

  group('Receptionist Models Serialization Tests', () {
    test('PatientRx converts to and from Json seamlessly', () {
      final now = DateTime.now();
      final patient = PatientRx(
        id: 'PAT-001',
        phone: '+919876500000',
        name: 'Ravi Kumar',
        ageValue: 35,
        ageUnit: AgeUnit.years,
        ageRecordedOn: now,
        gender: Gender.male,
        createdAt: now,
        createdBy: 'reception',
      );

      final json = patient.toJson();
      expect(json['phone'], '+919876500000');
      expect(json['name'], 'Ravi Kumar');

      final restored = PatientRx.fromJson(json);
      expect(restored.id, 'PAT-001');
      expect(restored.name, 'Ravi Kumar');
      expect(restored.calculatedAgeYears, 35);
    });

    test('VisitRx converts to and from Json seamlessly', () {
      final now = DateTime.now();
      final visit = VisitRx(
        id: 'VISIT-001',
        patientId: 'PAT-001',
        patientName: 'Ravi Kumar',
        phone: '+919876500000',
        ageLabel: '35 yrs',
        gender: 'male',
        doctorId: 'ramprasath',
        doctorName: 'Dr. D. R. Ramprasath',
        date: '2026-11-10',
        source: VisitSource.walkin,
        tokenNo: 5,
        createdBy: 'reception',
        createdAt: now,
        updatedAt: now,
      );

      final json = visit.toJson();
      expect(json['tokenNo'], 5);
      expect(json['status'], 'waiting');

      final restored = VisitRx.fromJson(json);
      expect(restored.tokenNo, 5);
      expect(restored.patientName, 'Ravi Kumar');
      expect(restored.isWaiting, isTrue);
    });

    test('BillRx converts to and from Json seamlessly', () {
      final now = DateTime.now();
      final bill = BillRx(
        id: 'BILL-20261110-001',
        patientId: 'PAT-001',
        patientName: 'Ravi Kumar',
        patientPhone: '+919876500000',
        doctorName: 'Dr. D. R. Ramprasath',
        doctorSpecialty: 'Orthopaedics',
        date: '2026-11-10',
        items: const [
          BillLineItem(
            id: 'item_1',
            category: BillCategory.consultation,
            name: 'Consultation Fee',
            amount: 500.0,
          ),
        ],
        totalAmount: 500.0,
        createdAt: now,
      );

      final json = bill.toJson();
      expect(json['totalAmount'], 500.0);
      expect((json['items'] as List).length, 1);

      final restored = BillRx.fromJson(json);
      expect(restored.totalAmount, 500.0);
      expect(restored.isPending, isTrue);
      expect(restored.items.first.name, 'Consultation Fee');
    });

    test('SurgeryRx converts to and from Json seamlessly', () {
      final now = DateTime.now();
      final surgery = SurgeryRx(
        id: 'SURG-001',
        patientId: 'PAT-001',
        patientName: 'Ravi Kumar',
        phone: '+919876500000',
        doctorId: 'ramprasath',
        doctorName: 'Dr. D. R. Ramprasath',
        procedureName: 'Total Knee Replacement',
        procedureType: 'Major',
        dateStatus: SurgeryDateStatus.awaitingReception,
        location: 'OR-1',
        source: SurgerySource.doctor,
        createdAt: now,
        createdBy: 'doctor',
        updatedAt: now,
      );

      final json = surgery.toJson();
      expect(json['procedureName'], 'Total Knee Replacement');
      expect(json['dateStatus'], 'awaitingReception');

      final restored = SurgeryRx.fromJson(json);
      expect(restored.procedureName, 'Total Knee Replacement');
      expect(restored.isAwaitingDate, isTrue);
    });

    test('MedicalReport converts to and from Json with patientId and storageUrl', () {
      final now = DateTime.now();
      final report = MedicalReport(
        id: 'REP-001',
        name: 'Knee_Xray.pdf',
        extension: 'pdf',
        uploadedAt: now,
        fileSizeBytes: 2048500,
        localPath: '/storage/Knee_Xray.pdf',
        patientId: 'PAT-001',
        storageUrl: 'https://storage.googleapis.com/reports/REP-001.pdf',
      );

      final json = report.toJson();
      expect(json['id'], 'REP-001');
      expect(json['patientId'], 'PAT-001');
      expect(json['storageUrl'], 'https://storage.googleapis.com/reports/REP-001.pdf');

      final restored = MedicalReport.fromJson(json);
      expect(restored.id, 'REP-001');
      expect(restored.name, 'Knee_Xray.pdf');
      expect(restored.patientId, 'PAT-001');
      expect(restored.storageUrl, 'https://storage.googleapis.com/reports/REP-001.pdf');
    });

    test('Doctor patient creation and duplicate phone detection via repository', () async {
      final repo = InMemoryPatientsRepository();
      final now = DateTime.now();

      final newPatient = PatientRx(
        id: 'PAT-DOC-001',
        phone: '+919876543210',
        name: 'S. Meenakshi Sundaram',
        ageValue: 28,
        ageUnit: AgeUnit.years,
        ageRecordedOn: now,
        gender: Gender.female,
        source: PatientSource.reception,
        isRegistered: true,
        createdAt: now,
        createdBy: 'Dr. L. V. Anuradha',
      );

      await repo.upsert(newPatient);

      final found = await repo.findByPhone('+919876543210');
      expect(found, isNotNull);
      expect(found!.name, 'S. Meenakshi Sundaram');
      expect(found.createdBy, 'Dr. L. V. Anuradha');

      final notFound = await repo.findByPhone('+919999900000');
      expect(notFound, isNull);
    });
  });

  group('Bell Call and Pharmacy Serialization Tests', () {
    test('BellCallRx converts to and from Json seamlessly', () {
      final now = DateTime.now();
      final bell = BellCallRx(
        id: 'BELL-001',
        doctorId: 'ramprasath',
        doctorName: 'Dr. D. R. Ramprasath',
        createdAt: now,
      );

      final json = bell.toJson();
      expect(json['status'], 'ringing');

      final restored = BellCallRx.fromJson(json);
      expect(restored.isRinging, isTrue);
      expect(restored.doctorName, 'Dr. D. R. Ramprasath');
    });

    test('BellCallRx supports stopped status', () {
      final now = DateTime.now();
      final bell = BellCallRx(
        id: 'BELL-002',
        doctorId: 'anuradha',
        doctorName: 'Dr. L. V. Anuradha',
        createdAt: now,
        status: BellCallStatus.stopped,
      );

      final json = bell.toJson();
      expect(json['status'], 'stopped');

      final restored = BellCallRx.fromJson(json);
      expect(restored.status, BellCallStatus.stopped);
      expect(restored.isRinging, isFalse);
    });

    test('MedicineRx stock tracking functions properly', () {
      final med = MedicineRx(
        id: 'med_test',
        brandName: 'Dolo 650',
        genericName: 'Paracetamol',
        form: 'Tablet',
        strength: '650 mg',
        specialty: 'general',
        quantityInStock: 15,
        lowStockThreshold: 20,
      );

      expect(med.isLowStock, isTrue);
      expect(med.isOutOfStock, isFalse);

      final updated = med.copyWith(quantityInStock: 50);
      expect(updated.isLowStock, isFalse);
    });
  });

  group('SecretHasher and Brute Force Defense Tests', () {
    setUp(() {
      SecretHasher.resetAttempts('9090909090');
      SecretHasher.resetAttempts('2222222222');
      SecretHasher.resetAttempts('8888888888');
      SecretHasher.resetAttempts('9999999999');
      SecretHasher.resetAttempts('9360769576');
    });

    test('Validates Receptionist 1 (9090909090 / 909090)', () {
      expect(
        SecretHasher.verifySecretCode(
          phone: '9090909090',
          enteredCode: '909090',
        ),
        isTrue,
      );
    });

    test('Validates Receptionist 2 (2222222222 / 222222)', () {
      expect(
        SecretHasher.verifySecretCode(
          phone: '2222222222',
          enteredCode: '222222',
        ),
        isTrue,
      );
    });

    test('Validates Dr. Anuradha (8888888888 / 888888)', () {
      expect(
        SecretHasher.verifySecretCode(
          phone: '8888888888',
          enteredCode: '888888',
        ),
        isTrue,
      );
    });

    test('Validates Dr. Ramprasath (9999999999 / 999999)', () {
      expect(
        SecretHasher.verifySecretCode(
          phone: '9999999999',
          enteredCode: '999999',
        ),
        isTrue,
      );
    });

    test('Validates Clinic Admin (9360769576 / 230505)', () {
      expect(
        SecretHasher.verifySecretCode(
          phone: '9360769576',
          enteredCode: '230505',
        ),
        isTrue,
      );
    });

    test('Rejects invalid secret codes', () {
      expect(
        SecretHasher.verifySecretCode(
          phone: '9360769576',
          enteredCode: '000000',
        ),
        isFalse,
      );
    });

    test('Enforces lockout after 5 consecutive failed attempts', () {
      const testPhone = '9360769576';
      SecretHasher.resetAttempts(testPhone);

      for (int i = 0; i < 5; i++) {
        SecretHasher.verifySecretCode(
          phone: testPhone,
          enteredCode: '00000$i',
        );
      }

      // 6th attempt with CORRECT code should now be blocked by lockout
      expect(SecretHasher.isLockedOut(testPhone), isTrue);
      expect(
        SecretHasher.verifySecretCode(
          phone: testPhone,
          enteredCode: '230505',
        ),
        isFalse,
      );

      // Resetting attempts unblocks
      SecretHasher.resetAttempts(testPhone);
      expect(SecretHasher.isLockedOut(testPhone), isFalse);
      expect(
        SecretHasher.verifySecretCode(
          phone: testPhone,
          enteredCode: '230505',
        ),
        isTrue,
      );
    });
  });

  group('SessionNotifier Role Resolution Tests', () {
    test('Identifies Admin phone correctly', () {
      expect(SessionNotifier.isAdminPhone('9360769576'), isTrue);
      expect(SessionNotifier.isAdminPhone('+919360769576'), isTrue);
      expect(SessionNotifier.isAdminPhone('9090909090'), isFalse);
    });

    test('Identifies Receptionist phones correctly', () {
      expect(SessionNotifier.isReceptionistPhone('9090909090'), isTrue);
      expect(SessionNotifier.isReceptionistPhone('+919090909090'), isTrue);
      expect(SessionNotifier.isReceptionistPhone('2222222222'), isTrue);
      expect(SessionNotifier.isReceptionistPhone('+912222222222'), isTrue);
      expect(SessionNotifier.isReceptionistPhone('9999999999'), isFalse);
    });

    test('Identifies Doctor phones correctly', () {
      expect(SessionNotifier.isDoctorPhone('8888888888'), isTrue);
      expect(SessionNotifier.isDoctorPhone('+918888888888'), isTrue);
      expect(SessionNotifier.isDoctorPhone('9999999999'), isTrue);
      expect(SessionNotifier.isDoctorPhone('+919999999999'), isTrue);
      expect(SessionNotifier.isDoctorPhone('9360769576'), isFalse);
    });

    test('Identifies Staff and Admin collectively', () {
      expect(SessionNotifier.isStaffOrAdminPhone('9360769576'), isTrue);
      expect(SessionNotifier.isStaffOrAdminPhone('9090909090'), isTrue);
      expect(SessionNotifier.isStaffOrAdminPhone('2222222222'), isTrue);
      expect(SessionNotifier.isStaffOrAdminPhone('8888888888'), isTrue);
      expect(SessionNotifier.isStaffOrAdminPhone('9999999999'), isTrue);
      expect(SessionNotifier.isStaffOrAdminPhone('9566024185'), isFalse); // Regular Patient
    });
  });

  group('OtpValidator Integration Tests', () {
    test('Validates all 5 roles through OtpValidator.verifyForPhone', () {
      SecretHasher.resetAttempts('9360769576');
      SecretHasher.resetAttempts('9090909090');
      SecretHasher.resetAttempts('2222222222');
      SecretHasher.resetAttempts('8888888888');
      SecretHasher.resetAttempts('9999999999');

      // Admin
      expect(OtpValidator.verifyForPhone('230505', '+919360769576'), isTrue);
      // Receptionist 1
      expect(OtpValidator.verifyForPhone('909090', '+919090909090'), isTrue);
      // Receptionist 2
      expect(OtpValidator.verifyForPhone('222222', '+912222222222'), isTrue);
      // Dr. Anuradha
      expect(OtpValidator.verifyForPhone('888888', '+918888888888'), isTrue);
      // Dr. Ramprasath
      expect(OtpValidator.verifyForPhone('999999', '+919999999999'), isTrue);
      // Dr. Ramprasath legacy 5-digit
      expect(OtpValidator.verifyForPhone('99999', '+919999999999'), isTrue);
    });

    test('Patient fallback verifies standard mock OTP 123456', () {
      const patientPhone = '+919566024185';
      expect(OtpValidator.verifyForPhone('123456', patientPhone), isTrue);
      expect(OtpValidator.verifyForPhone('000000', patientPhone), isFalse);
    });

    test('Patient test phone +91 98989 89898 verifies code 989898', () {
      const testPatient = '+91 98989 89898';
      expect(OtpValidator.verifyForPhone('989898', testPatient), isTrue);
      expect(OtpValidator.verifyForPhone('989898', '9898989898'), isTrue);
      expect(SessionNotifier.isStaffOrAdminPhone(testPatient), isFalse); // Confirmed as Patient
    });
  });
}
