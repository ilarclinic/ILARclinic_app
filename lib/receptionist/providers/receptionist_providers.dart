import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/bill_rx.dart';
import '../data/models/clinic_config_rx.dart';
import '../data/models/patient_rx.dart';
import '../data/models/staff_rx.dart';
import '../data/models/surgery_rx.dart';
import '../data/models/visit_rx.dart';
import '../data/repositories/bills_repository.dart';
import '../data/repositories/clinic_config_repository.dart';
import '../data/repositories/patients_repository.dart';
import '../data/repositories/sms_log_repository.dart';
import '../data/repositories/staff_repository.dart';
import '../data/repositories/surgeries_repository.dart';
import '../data/repositories/visits_repository.dart';

import '../data/repositories/firestore_bills_repository.dart';
import '../data/repositories/firestore_patients_repository.dart';
import '../data/repositories/firestore_surgeries_repository.dart';
import '../data/repositories/firestore_visits_repository.dart';

// Repositories backed by Cloud Firestore with local memory sync
final patientsRepositoryProvider = Provider<PatientsRepository>((ref) {
  return FirestorePatientsRepository();
});

final visitsRepositoryProvider = Provider<VisitsRepository>((ref) {
  return FirestoreVisitsRepository();
});

final billsRepositoryProvider = Provider<BillsRepository>((ref) {
  return FirestoreBillsRepository();
});

final surgeriesRepositoryProvider = Provider<SurgeriesRepository>((ref) {
  return FirestoreSurgeriesRepository();
});

final smsLogRepositoryProvider = Provider<SmsLogRepository>((ref) {
  return InMemorySmsLogRepository();
});

final staffRepositoryProvider = Provider<StaffRepository>((ref) {
  return InMemoryStaffRepository();
});

final clinicConfigRepositoryProvider = Provider<ClinicConfigRepository>((ref) {
  return InMemoryClinicConfigRepository();
});

// Live streams
final patientsStreamProvider = StreamProvider<List<PatientRx>>((ref) {
  final repo = ref.watch(patientsRepositoryProvider);
  return repo.streamPatients();
});

final visitsStreamProvider = StreamProvider<List<VisitRx>>((ref) {
  final repo = ref.watch(visitsRepositoryProvider);
  return repo.streamAll();
});

final billsStreamProvider = StreamProvider<List<BillRx>>((ref) {
  final repo = ref.watch(billsRepositoryProvider);
  return repo.streamAll();
});

final surgeriesStreamProvider = StreamProvider<List<SurgeryRx>>((ref) {
  final repo = ref.watch(surgeriesRepositoryProvider);
  return repo.streamAll();
});

final staffStreamProvider = StreamProvider<StaffRx>((ref) {
  final repo = ref.watch(staffRepositoryProvider);
  return repo.streamCurrentStaff();
});

final clinicConfigStreamProvider = StreamProvider<ClinicConfig>((ref) {
  final repo = ref.watch(clinicConfigRepositoryProvider);
  return repo.streamConfig();
});

// Unseen pending bills badge counter
final unseenPendingBillsCountProvider = Provider<int>((ref) {
  final billsAsync = ref.watch(billsStreamProvider);
  return billsAsync.maybeWhen(
    data: (bills) => bills.where((b) => b.isPending && !b.isSeenByReceptionist).length,
    orElse: () => 0,
  );
});

// Surgeries needing date badge counter
final surgeriesNeedingDateCountProvider = Provider<int>((ref) {
  final surgeriesAsync = ref.watch(surgeriesStreamProvider);
  return surgeriesAsync.maybeWhen(
    data: (surgeries) => surgeries.where((s) => s.isAwaitingDate).length,
    orElse: () => 0,
  );
});

