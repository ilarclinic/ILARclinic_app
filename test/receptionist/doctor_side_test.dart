import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/receptionist/data/models/bill_rx.dart';
import 'package:ilarclinic/receptionist/data/models/patient_rx.dart';
import 'package:ilarclinic/receptionist/data/models/surgery_rx.dart';
import 'package:ilarclinic/receptionist/data/repositories/bills_repository.dart';
import 'package:ilarclinic/receptionist/data/repositories/patients_repository.dart';
import 'package:ilarclinic/receptionist/data/repositories/surgeries_repository.dart';
import 'package:ilarclinic/receptionist/data/repositories/visits_repository.dart';
import 'package:ilarclinic/receptionist/providers/billing_provider.dart';
import 'package:ilarclinic/receptionist/providers/billing_service.dart';

void main() {
  group('Receptionist Module - Backend and Doctor-Side Event Tests', () {
    late PatientsRepository patientsRepo;
    late VisitsRepository visitsRepo;
    late BillsRepository billsRepo;
    late SurgeriesRepository surgeriesRepo;
    late BillingService billingService;
    late BillingProvider billingProvider;

    setUp(() {
      patientsRepo = InMemoryPatientsRepository();
      visitsRepo = InMemoryVisitsRepository();
      billsRepo = InMemoryBillsRepository();
      surgeriesRepo = InMemorySurgeriesRepository();
      billingService = BillingService(billsRepo);
      billingProvider = BillingProvider(billingService, patientsRepo);
    });

    test(
      'Doctor-side event: createBillFromPrescription creates live pending bill',
      () async {
        // 1. Setup a patient
        final patient = PatientRx(
          id: 'PAT-101',
          phone: '+919876543210',
          name: 'Ramesh Kumar',
          ageValue: 34,
          ageUnit: AgeUnit.years,
          ageRecordedOn: DateTime.now(),
          gender: Gender.male,
          source: PatientSource.reception,
          isRegistered: true,
          registrationFeeBilled: false,
          createdAt: DateTime.now(),
          createdBy: 'Priya',
        );
        await patientsRepo.upsert(patient);

        // 2. Doctor finishes consultation and sends prescription items
        final items = [
          const BillLineItem(
            id: 'ITEM-1',
            category: BillCategory.consultation,
            name: 'Consultation Fee',
            amount: 500.0,
          ),
          const BillLineItem(
            id: 'ITEM-2',
            category: BillCategory.medicine,
            name: 'Paracetamol & Aceclofenac',
            amount: 340.0,
          ),
        ];

        final bill = await billingProvider.createBillFromPrescription(
          prescriptionId: 'RX-999',
          patientId: patient.id,
          patientName: patient.name,
          patientPhone: patient.phone,
          doctorName: 'Dr. D. R. Ramprasath',
          doctorSpecialty: 'Orthopaedics',
          dateYMD: '2026-10-31',
          items: items,
        );

        expect(bill.id, startsWith('BILL-20261031-'));
        expect(bill.totalAmount, 840.0);
        expect(bill.paymentStatus, PaymentStatus.pending);
        expect(bill.isSeenByReceptionist, false);

        // Verify live stream reflects it
        final allBills = await billsRepo.streamAll().first;
        expect(allBills.length, 1);
        expect(allBills.first.id, bill.id);
      },
    );

    test('Doctor-side event: surgeries.upsertFromDoctor with askReceptionistForDate', () async {
      final surgery = await surgeriesRepo.upsertFromDoctor(
        patientId: 'PAT-202',
        patientName: 'Kavitha S.',
        phone: '+919841234567',
        doctorId: 'ramprasath',
        doctorName: 'Dr. D. R. Ramprasath',
        procedureName: 'Total Knee Replacement',
        procedureType: 'Major',
        askReceptionistForDate: true,
        location: 'OR-1, Main Surgical Wing',
        notes: 'Implant size 4 recommended',
      );

      expect(surgery.isAwaitingDate, true);
      expect(surgery.dateStatus, SurgeryDateStatus.awaitingReception);
      expect(surgery.surgeryDate, isNull);

      // Receptionist schedules the date
      final targetDate = DateTime(2026, 11, 15);
      await surgeriesRepo.setDate(
        surgeryId: surgery.id,
        date: targetDate,
        changedBy: 'Priya',
      );

      final updatedList = await surgeriesRepo.streamAll().first;
      final updated = updatedList.firstWhere((s) => s.id == surgery.id);

      expect(updated.isAwaitingDate, false);
      expect(updated.dateStatus, SurgeryDateStatus.scheduled);
      expect(updated.surgeryDate, targetDate);
      expect(updated.dateHistory.length, 1);
      expect(updated.dateHistory.first.changedBy, 'Priya');
    });

    test('Registration fee billed once only — no double charge', () async {
      final patient = PatientRx(
        id: 'PAT-303',
        phone: '+919988776655',
        name: 'Anand V.',
        ageValue: 28,
        ageUnit: AgeUnit.years,
        ageRecordedOn: DateTime.now(),
        gender: Gender.male,
        source: PatientSource.reception,
        isRegistered: true,
        registrationFeeBilled: false,
        createdAt: DateTime.now(),
        createdBy: 'Priya',
      );
      await patientsRepo.upsert(patient);

      // First bill: Pre-consultation bill includes registration fee
      final bill1 = await billingProvider.createPreConsultationBill(
        patient: patient,
        doctorName: 'Dr. D. R. Ramprasath',
        doctorSpecialty: 'Orthopaedics',
        dateYMD: '2026-10-31',
        registrationFee: 200.0,
      );
      expect(bill1, isNotNull);
      expect(bill1!.totalAmount, 200.0);

      final updatedPatient = await patientsRepo.getById(patient.id);
      expect(updatedPatient!.registrationFeeBilled, true);

      // Second attempt to create pre-consultation bill returns null
      final bill2 = await billingProvider.createPreConsultationBill(
        patient: updatedPatient,
        doctorName: 'Dr. D. R. Ramprasath',
        doctorSpecialty: 'Orthopaedics',
        dateYMD: '2026-10-31',
      );
      expect(bill2, isNull);
    });

    test(
      'Walk-in atomic token generation increments per doctor per day',
      () async {
        final v1 = await visitsRepo.createWalkIn(
          patientId: 'PAT-1',
          patientName: 'P1',
          phone: '+919000000001',
          ageLabel: '30 yrs',
          gender: 'MALE',
          doctorId: 'ramprasath',
          doctorName: 'Dr. D. R. Ramprasath',
          dateYMD: '2026-10-31',
          createdBy: 'Priya',
        );

        final v2 = await visitsRepo.createWalkIn(
          patientId: 'PAT-2',
          patientName: 'P2',
          phone: '+919000000002',
          ageLabel: '45 yrs',
          gender: 'FEMALE',
          doctorId: 'ramprasath',
          doctorName: 'Dr. D. R. Ramprasath',
          dateYMD: '2026-10-31',
          createdBy: 'Priya',
        );

        // Another doctor starts from token 1
        final v3 = await visitsRepo.createWalkIn(
          patientId: 'PAT-3',
          patientName: 'P3',
          phone: '+919000000003',
          ageLabel: '24 yrs',
          gender: 'FEMALE',
          doctorId: 'anuradha',
          doctorName: 'Dr. L. V. Anuradha',
          dateYMD: '2026-10-31',
          createdBy: 'Priya',
        );

        expect(v1.tokenNo, 1);
        expect(v2.tokenNo, 2);
        expect(v3.tokenNo, 1);
      },
    );
  });
}
