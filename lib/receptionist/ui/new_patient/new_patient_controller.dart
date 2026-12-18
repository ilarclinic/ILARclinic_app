import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/visit_vitals.dart';
import '../../../core/services/clinic_notification_service.dart';
import '../../data/models/clinic_config_rx.dart';
import '../../data/models/patient_rx.dart';
import '../../data/models/visit_rx.dart';
import '../../data/repositories/patients_repository.dart';
import '../../data/repositories/staff_repository.dart';
import '../../data/repositories/visits_repository.dart';
import '../../providers/billing_provider.dart';
import '../../providers/receptionist_providers.dart';

enum LookupStatus {
  idle,
  loading,
  notFound,
  returningPatient,
  onlineBookingToday,
  alreadyInQueueSameDoctor,
  inQueueOtherDoctor,
}

class NewPatientState {
  final String phone;
  final String name;
  final int? ageValue;
  final AgeUnit ageUnit;
  final Gender? gender;
  final String? guardianName;
  final String? guardianRelation;
  final String? selectedDoctorId;
  final String? reason;
  final String spo2;
  final String pulse;
  final String bp;
  final String temperature;
  final String rr;
  final String height;
  final String weight;
  final String pedalEdema;
  final bool deskConsent;
  final bool isSaving;
  final bool isFieldsLocked;
  final LookupStatus lookupStatus;
  final PatientRx? existingPatient;
  final VisitRx? existingVisit;
  final int? lastCreatedToken;
  final String? errorMessage;

  const NewPatientState({
    this.phone = '',
    this.name = '',
    this.ageValue,
    this.ageUnit = AgeUnit.years,
    this.gender,
    this.guardianName,
    this.guardianRelation,
    this.selectedDoctorId,
    this.reason,
    this.spo2 = '',
    this.pulse = '',
    this.bp = '',
    this.temperature = '',
    this.rr = '',
    this.height = '',
    this.weight = '',
    this.pedalEdema = 'Absent',
    this.deskConsent = false,
    this.isSaving = false,
    this.isFieldsLocked = false,
    this.lookupStatus = LookupStatus.idle,
    this.existingPatient,
    this.existingVisit,
    this.lastCreatedToken,
    this.errorMessage,
  });

  bool get isUnder18 {
    if (ageValue == null) return false;
    if (ageUnit == AgeUnit.months) return true;
    return (ageValue ?? 0) < 18;
  }

  bool isValid(ClinicConfig config) {
    if (phone.length != 10) return false;
    if (name.trim().length < 2) return false;
    if (ageValue == null || ageValue! < 0 || ageValue! > 120) return false;
    if (ageUnit == AgeUnit.months && (ageValue! < 1 || ageValue! > 24)) return false;
    if (isUnder18 && ((guardianName?.trim().length ?? 0) < 2 || guardianRelation == null)) {
      return false;
    }
    if (gender == null) return false;
    if (selectedDoctorId == null) return false;
    if (config.requireDeskConsent && !deskConsent) return false;
    return true;
  }

  NewPatientState copyWith({
    String? phone,
    String? name,
    int? ageValue,
    AgeUnit? ageUnit,
    Gender? gender,
    String? guardianName,
    String? guardianRelation,
    String? selectedDoctorId,
    String? reason,
    String? spo2,
    String? pulse,
    String? bp,
    String? temperature,
    String? rr,
    String? height,
    String? weight,
    String? pedalEdema,
    bool? deskConsent,
    bool? isSaving,
    bool? isFieldsLocked,
    LookupStatus? lookupStatus,
    PatientRx? existingPatient,
    VisitRx? existingVisit,
    int? lastCreatedToken,
    String? errorMessage,
  }) {
    return NewPatientState(
      phone: phone ?? this.phone,
      name: name ?? this.name,
      ageValue: ageValue ?? this.ageValue,
      ageUnit: ageUnit ?? this.ageUnit,
      gender: gender ?? this.gender,
      guardianName: guardianName ?? this.guardianName,
      guardianRelation: guardianRelation ?? this.guardianRelation,
      selectedDoctorId: selectedDoctorId ?? this.selectedDoctorId,
      reason: reason ?? this.reason,
      spo2: spo2 ?? this.spo2,
      pulse: pulse ?? this.pulse,
      bp: bp ?? this.bp,
      temperature: temperature ?? this.temperature,
      rr: rr ?? this.rr,
      height: height ?? this.height,
      weight: weight ?? this.weight,
      pedalEdema: pedalEdema ?? this.pedalEdema,
      deskConsent: deskConsent ?? this.deskConsent,
      isSaving: isSaving ?? this.isSaving,
      isFieldsLocked: isFieldsLocked ?? this.isFieldsLocked,
      lookupStatus: lookupStatus ?? this.lookupStatus,
      existingPatient: existingPatient ?? this.existingPatient,
      existingVisit: existingVisit ?? this.existingVisit,
      lastCreatedToken: lastCreatedToken ?? this.lastCreatedToken,
      errorMessage: errorMessage,
    );
  }

  /// Builds a nullable [VisitVitals] when any vital or non-default pedal edema is filled.
  VisitVitals? buildVitals({String? recordedBy, DateTime? recordedAt}) {
    final vitals = VisitVitals(
      spo2: spo2,
      pulse: pulse,
      bp: bp,
      temperature: temperature,
      rr: rr,
      height: height,
      weight: weight,
      pedalEdema: pedalEdema,
      recordedBy: recordedBy,
      recordedAt: recordedAt,
    );
    return vitals.hasAnyValue ? vitals : null;
  }
}

class NewPatientController extends StateNotifier<NewPatientState> {
  final PatientsRepository _patientsRepo;
  final VisitsRepository _visitsRepo;
  final BillingProvider _billingProvider;
  final StaffRepository _staffRepo;

  NewPatientController(
    this._patientsRepo,
    this._visitsRepo,
    this._billingProvider,
    this._staffRepo,
  ) : super(const NewPatientState());

  void setPhone(String raw) {
    final clean = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final tenDigits = clean.length > 10 ? clean.substring(clean.length - 10) : clean;
    state = state.copyWith(phone: tenDigits);
    if (tenDigits.length == 10) {
      lookupPhone(tenDigits);
    } else {
      state = state.copyWith(
        lookupStatus: LookupStatus.idle,
        existingPatient: null,
        existingVisit: null,
        isFieldsLocked: false,
      );
    }
  }

  void setName(String val) => state = state.copyWith(name: val);
  void setAge(int? val) => state = state.copyWith(ageValue: val);
  void setAgeUnit(AgeUnit unit) => state = state.copyWith(ageUnit: unit);
  void setGender(Gender g) => state = state.copyWith(gender: g);
  void setGuardianName(String g) => state = state.copyWith(guardianName: g);
  void setGuardianRelation(String? r) => state = state.copyWith(guardianRelation: r);
  void setDoctor(String doctorId) => state = state.copyWith(selectedDoctorId: doctorId);
  void setReason(String r) => state = state.copyWith(reason: r);
  void setSpo2(String val) => state = state.copyWith(spo2: val);
  void setPulse(String val) => state = state.copyWith(pulse: val);
  void setBp(String val) => state = state.copyWith(bp: val);
  void setTemperature(String val) => state = state.copyWith(temperature: val);
  void setRr(String val) => state = state.copyWith(rr: val);
  void setHeight(String val) => state = state.copyWith(height: val);
  void setWeight(String val) => state = state.copyWith(weight: val);
  void setPedalEdema(String val) => state = state.copyWith(pedalEdema: val);
  void setDeskConsent(bool c) => state = state.copyWith(deskConsent: c);

  void unlockFields() {
    state = state.copyWith(isFieldsLocked: false);
  }

  Future<void> lookupPhone(String phone10) async {
    state = state.copyWith(lookupStatus: LookupStatus.loading);
    final todayYMD = DateTime.now().toIso8601String().split('T')[0];
    final foundPatient = await _patientsRepo.findByPhone(phone10);

    if (foundPatient == null) {
      state = state.copyWith(
        lookupStatus: LookupStatus.notFound,
        existingPatient: null,
        existingVisit: null,
        isFieldsLocked: false,
      );
      return;
    }

    final todayVisits = await _visitsRepo.getTodayQueueForPatient(foundPatient.id, todayYMD);

    // Check for online booking today
    final onlineVisit = todayVisits.where((v) => v.source == VisitSource.online && v.status == VisitStatus.booked).firstOrNull;
    if (onlineVisit != null) {
      state = state.copyWith(
        lookupStatus: LookupStatus.onlineBookingToday,
        existingPatient: foundPatient,
        existingVisit: onlineVisit,
        name: foundPatient.name,
        ageValue: foundPatient.calculatedAgeYears,
        ageUnit: AgeUnit.years,
        gender: foundPatient.gender,
        selectedDoctorId: onlineVisit.doctorId,
        isFieldsLocked: true,
      );
      return;
    }

    // Check for existing queue entry with same doctor
    final activeQueueVisits = todayVisits.where((v) =>
        v.status == VisitStatus.waiting ||
        v.status == VisitStatus.inConsultation ||
        v.status == VisitStatus.booked).toList();

    if (activeQueueVisits.isNotEmpty) {
      final sameDocVisit = activeQueueVisits.where((v) => v.doctorId == state.selectedDoctorId).firstOrNull;
      if (sameDocVisit != null) {
        state = state.copyWith(
          lookupStatus: LookupStatus.alreadyInQueueSameDoctor,
          existingPatient: foundPatient,
          existingVisit: sameDocVisit,
          name: foundPatient.name,
          ageValue: foundPatient.calculatedAgeYears,
          gender: foundPatient.gender,
          isFieldsLocked: true,
        );
        return;
      } else {
        state = state.copyWith(
          lookupStatus: LookupStatus.inQueueOtherDoctor,
          existingPatient: foundPatient,
          existingVisit: activeQueueVisits.first,
          name: foundPatient.name,
          ageValue: foundPatient.calculatedAgeYears,
          gender: foundPatient.gender,
          isFieldsLocked: true,
        );
        return;
      }
    }

    // Returning patient, not in today's queue
    state = state.copyWith(
      lookupStatus: LookupStatus.returningPatient,
      existingPatient: foundPatient,
      name: foundPatient.name,
      ageValue: foundPatient.calculatedAgeYears,
      ageUnit: AgeUnit.years,
      gender: foundPatient.gender,
      guardianName: foundPatient.guardianName,
      guardianRelation: foundPatient.guardianRelation,
      isFieldsLocked: true,
    );
  }

  Future<bool> checkInOnlineBooking() async {
    if (state.existingVisit == null) return false;
    state = state.copyWith(isSaving: true);
    final staff = await _staffRepo.getCurrentStaff();
    final vitals = state.buildVitals(
      recordedBy: staff.name,
      recordedAt: DateTime.now(),
    );
    await _visitsRepo.checkIn(state.existingVisit!.id, vitals: vitals);
    state = state.copyWith(
      isSaving: false,
      lastCreatedToken: state.existingVisit!.tokenNo,
    );
    return true;
  }

  Future<int?> submitAddPatient(ClinicConfig config) async {
    if (!state.isValid(config)) return null;
    state = state.copyWith(isSaving: true, errorMessage: null);

    try {
      final staff = await _staffRepo.getCurrentStaff();
      final now = DateTime.now();
      final todayYMD = now.toIso8601String().split('T')[0];

      // 1. Patient Upsert
      final patientId = state.existingPatient?.id ??
          'PAT-${now.millisecondsSinceEpoch % 1000000}';

      final patient = PatientRx(
        id: patientId,
        phone: '+91${state.phone}',
        name: state.name.trim(),
        ageValue: state.ageValue ?? 0,
        ageUnit: state.ageUnit,
        ageRecordedOn: now,
        gender: state.gender!,
        guardianName: state.isUnder18 ? state.guardianName?.trim() : null,
        guardianRelation: state.isUnder18 ? state.guardianRelation : null,
        source: PatientSource.reception,
        isRegistered: true,
        registrationFeeBilled: state.existingPatient?.registrationFeeBilled ?? false,
        deskConsentAt: now,
        createdAt: state.existingPatient?.createdAt ?? now,
        createdBy: staff.name,
      );

      await _patientsRepo.upsert(patient);

      // 2. Doctor details
      final doc = config.doctors.firstWhere(
        (d) => d.id == state.selectedDoctorId,
        orElse: () => config.doctors.first,
      );

      // 3. Create Walk-in Visit (including optional receptionist vitals)
      final vitals = state.buildVitals(
        recordedBy: staff.name,
        recordedAt: now,
      );
      final visit = await _visitsRepo.createWalkIn(
        patientId: patient.id,
        patientName: patient.name,
        phone: patient.phone,
        ageLabel: patient.ageDisplayLabel,
        gender: patient.gender.name.toUpperCase(),
        doctorId: doc.id,
        doctorName: doc.name,
        dateYMD: todayYMD,
        reason: state.reason,
        vitals: vitals,
        createdBy: staff.name,
      );

      // 4. Pre-consultation bill if required
      if (!patient.registrationFeeBilled && config.autoRegistrationBill) {
        await _billingProvider.createPreConsultationBill(
          patient: patient,
          doctorName: doc.name,
          doctorSpecialty: doc.specialty,
          dateYMD: todayYMD,
          visitId: visit.id,
          registrationFee: config.fees.registration,
        );
      }

      // Remember last chosen doctor in staff settings
      await _staffRepo.updateSettings(
        staff.settings.copyWith(defaultDoctorId: doc.id),
      );

      state = state.copyWith(
        isSaving: false,
        lastCreatedToken: visit.tokenNo,
      );

      // Notify assigned doctor about walk-in
      try {
        await ClinicNotificationService.onWalkInAdded(
          patientName: patient.name,
          patientPhone: patient.phone,
          doctorId: doc.id,
          tokenNo: visit.tokenNo,
        );
      } catch (_) {}

      return visit.tokenNo;
    } catch (e) {
      state = state.copyWith(
        isSaving: false,
        errorMessage: 'Failed to register patient. Please try again.',
      );
      return null;
    }
  }

  void resetForm({bool keepDoctor = true}) {
    final docId = keepDoctor ? state.selectedDoctorId : null;
    state = NewPatientState(selectedDoctorId: docId);
  }
}

final newPatientControllerProvider =
    StateNotifierProvider<NewPatientController, NewPatientState>((ref) {
  final pRepo = ref.watch(patientsRepositoryProvider);
  final vRepo = ref.watch(visitsRepositoryProvider);
  final billProv = ref.watch(billingProvider);
  final staffRepo = ref.watch(staffRepositoryProvider);

  return NewPatientController(
    pRepo,
    vRepo,
    billProv,
    staffRepo,
  );
});

