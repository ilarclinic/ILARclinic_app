import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../shared/widgets/center_loading_overlay.dart';
import '../../../core/models/visit_vitals.dart';
import '../../../core/providers/records_provider.dart';
import '../../../core/services/clinic_notification_service.dart';
import '../../../core/services/follow_up_reminder_service.dart';
import '../../../core/services/sound_service.dart';
import '../../../receptionist/data/models/bill_rx.dart';
import '../../../receptionist/data/models/visit_rx.dart';
import '../../../receptionist/providers/billing_service.dart';
import '../../../receptionist/providers/receptionist_providers.dart';
import '../../../receptionist/ui/breakpoints.dart';
import '../../../receptionist/ui/shared/rx_formatters.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';
import '../../data/models/bell_call_rx.dart';
import '../../data/models/medicine_rx.dart';
import '../../data/models/prescription_rx.dart';
import '../../providers/doctor_providers.dart';
import '../../providers/doctor_session_provider.dart';
import 'prescription_letterhead_widget.dart';

class DoctorConsultationScreen extends ConsumerStatefulWidget {
  final String visitId;

  const DoctorConsultationScreen({super.key, required this.visitId});

  @override
  ConsumerState<DoctorConsultationScreen> createState() =>
      _DoctorConsultationScreenState();
}

class _DoctorConsultationScreenState
    extends ConsumerState<DoctorConsultationScreen> {
  // ── 1. Vitals ──────────────────────────────────────────────────────────────
  final _spo2Ctrl = TextEditingController();
  final _pulseCtrl = TextEditingController();
  final _bpCtrl = TextEditingController();
  final _tempCtrl = TextEditingController();
  final _rrCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();

  String _selectedPedalEdema = 'Absent';
  List<String> get _pedalEdemaPresets => kPedalEdemaPresets;

  // ── 2. Joint Examination (Ortho Block) ─────────────────────────────────────
  String _selectedJoint = 'Right knee';
  final _romCtrl = TextEditingController();
  bool _jointSwelling = false;
  bool _jointTenderness = false;

  // ── 3. Obstetric Details (Gynae Block) ──────────────────────────────────────
  DateTime? _lmpDate;
  DateTime? _eddDate;
  String? _gestationalAge;
  int _gravida = 0;
  int _para = 0;
  int _living = 0;
  int _abortions = 0;

  // ── 4. Clinical Findings ───────────────────────────────────────────────────
  final _clinicalFindingsCtrl = TextEditingController();

  // ── 5. History ─────────────────────────────────────────────────────────────
  final _medicalHistoryCtrl = TextEditingController();
  final _surgicalHistoryCtrl = TextEditingController();
  final _familyHistoryCtrl = TextEditingController();
  final _menstrualHistoryCtrl = TextEditingController();
  final _obstetricHistoryCtrl = TextEditingController();

  // ── 6. Complaints & Diagnosis ──────────────────────────────────────────────
  final _chiefComplaintsCtrl = TextEditingController();
  final _diagnosisCtrl = TextEditingController();

  // ── 7. Medications ─────────────────────────────────────────────────────────
  final List<PrescribedMedicineRx> _prescribedMeds = [];
  bool _showAddMedDropdown = false;
  final List<String> _doseOptions = const [
    '1-0-1',
    '1-0-0',
    '0-1-0',
    '0-0-1',
    '1-1-1',
    '1-1-0',
    '0-1-1',
    '1-0-0-1',
    'SOS',
    'Stat',
    'Once weekly',
  ];
  final List<String> _timingOptions = const [
    'After food',
    'Before food',
    'With food',
    'Empty stomach',
    'At bedtime',
    'As directed',
  ];
  final List<String> _daysOptions = const [
    '3 days',
    '5 days',
    '7 days',
    '10 days',
    '14 days',
    '15 days',
    '21 days',
    '30 days',
    '60 days',
    '90 days',
  ];

  // ── 8. Investigations Advised ───────────────────────────────────────────────
  final _investigationsCtrl = TextEditingController();

  // ── 9. Advice & Next Follow-Up ─────────────────────────────────────────────
  final _adviceCtrl = TextEditingController();
  final _followUpQtyCtrl = TextEditingController(text: '7');
  bool _hasFollowUp = true;
  String _followUpNumber = '7';
  String _followUpUnit = 'days';
  DateTime? _customFollowUpDate;

  // ── 10. Surgical Recommendations ───────────────────────────────────────────
  bool _surgeryRecommended = false;
  String? _selectedProcedureName;
  final _customProcedureCtrl = TextEditingController();
  final Set<String> _selectedProcedureTypes = {'Elective', 'Major'};
  bool _assignSurgeryToReceptionist = true;
  DateTime? _exactSurgeryDate;
  String _surgeryLocation = 'ILAR Clinic - Main OT Suite (Perambur BB Road)';
  final List<String> _surgeryLocations = const [
    'ILAR Clinic - Main OT Suite (Perambur BB Road)',
    'ILAR Clinic - Minor OT (Perambur Barracks Road)',
    'ILAR Clinic - Daycare OT (Kavaralpettai)',
    'Partner Hospital - Inpatient OT Suite',
  ];

  // ── 11. Billing Breakdown ──────────────────────────────────────────────────
  bool _billingEnabled = true;
  final _regFeeCtrl = TextEditingController(text: '100');
  late final TextEditingController _consultationFeeCtrl;
  final _admissionFeeCtrl = TextEditingController(text: '0');
  final _medicineFeeCtrl = TextEditingController(text: '0');
  final _procedureFeeCtrl = TextEditingController(text: '0');
  final _xrayFeeCtrl = TextEditingController(text: '0');
  final _otherFeeCtrl = TextEditingController(text: '0');

  // ── Previous / Historical Rx Selector ──────────────────────────────────────
  String? _selectedPreviousRxId;

  // Autosave
  Timer? _autosaveTimer;
  DateTime? _lastSavedAt;
  bool _isInitializedForVisit = false;

  // Bell Call state
  bool _isBellDebounced = false;
  Timer? _bellDebounceTimer;

  @override
  void initState() {
    super.initState();
    final doctor = ref.read(doctorSessionProvider);
    _consultationFeeCtrl = TextEditingController(
      text: doctor.defaultConsultationFee.toStringAsFixed(0),
    );

    _startAutosaveTimer();
  }

  void _ringCallBell() async {
    if (_isBellDebounced) return;

    final doctor = ref.read(doctorSessionProvider);
    await ref
        .read(bellCallsRepositoryProvider)
        .ringBell(doctor.id, doctor.name);

    setState(() => _isBellDebounced = true);
    _bellDebounceTimer?.cancel();
    // Re-enable in 1800 ms (less than 2 seconds, duration of MP3 audio)
    _bellDebounceTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _isBellDebounced = false);
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Reception call bell rung for ${doctor.name}'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _stopCallBell() async {
    final doctor = ref.read(doctorSessionProvider);
    _bellDebounceTimer?.cancel();
    await SoundService.stopDoorbellChime();
    await ref.read(bellCallsRepositoryProvider).stopBell(doctor.id);

    if (mounted) {
      setState(() => _isBellDebounced = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Call bell stopped'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  String? _existingRxId;

  void _populateFromExistingRx(PrescriptionRx rx, VisitRx visit) {
    if (_isInitializedForVisit) return;
    _isInitializedForVisit = true;
    _existingRxId = rx.id;

    if (rx.diagnosis.isNotEmpty) _diagnosisCtrl.text = rx.diagnosis;
    if (rx.clinicalFindings?.isNotEmpty == true) _clinicalFindingsCtrl.text = rx.clinicalFindings!;
    if (rx.chiefComplaints.isNotEmpty) _chiefComplaintsCtrl.text = rx.chiefComplaints;
    if (rx.medicalHistory?.isNotEmpty == true) _medicalHistoryCtrl.text = rx.medicalHistory!;
    if (rx.surgicalHistory?.isNotEmpty == true) _surgicalHistoryCtrl.text = rx.surgicalHistory!;
    if (rx.familyHistory?.isNotEmpty == true) _familyHistoryCtrl.text = rx.familyHistory!;
    if (rx.menstrualHistory?.isNotEmpty == true) _menstrualHistoryCtrl.text = rx.menstrualHistory!;
    if (rx.obstetricHistory?.isNotEmpty == true) _obstetricHistoryCtrl.text = rx.obstetricHistory!;
    if (rx.bp != null && rx.bp!.isNotEmpty) _bpCtrl.text = rx.bp!;
    if (rx.pulse != null && rx.pulse!.isNotEmpty) _pulseCtrl.text = rx.pulse!;
    if (rx.weight != null && rx.weight!.isNotEmpty) _weightCtrl.text = rx.weight!;
    if (rx.temperature != null && rx.temperature!.isNotEmpty) _tempCtrl.text = rx.temperature!;
    if (rx.spo2 != null && rx.spo2!.isNotEmpty) _spo2Ctrl.text = rx.spo2!;
    // Fill any remaining empty vitals from reception check-in triage
    _prefillVitalsFromVisit(visit, onlyIfEmpty: true);
    if (rx.dietInstructions?.isNotEmpty == true) _adviceCtrl.text = rx.dietInstructions!;
    if (rx.investigationsAdvised.isNotEmpty) {
      _investigationsCtrl.text = rx.investigationsAdvised.join(', ');
    }
    if (rx.medicines.isNotEmpty) {
      _prescribedMeds.clear();
      _prescribedMeds.addAll(rx.medicines);
    }
    if (rx.followUpDays != null) {
      _hasFollowUp = true;
      _followUpNumber = rx.followUpDays.toString();
      _followUpQtyCtrl.text = rx.followUpDays.toString();
    }
    if (rx.procedureAdvised != null && rx.procedureAdvised!.isNotEmpty) {
      _surgeryRecommended = true;
      _customProcedureCtrl.text = rx.procedureAdvised!;
      _selectedProcedureName = rx.procedureAdvised!;
    }
    if (rx.procedureTentativeDate != null) {
      _exactSurgeryDate = rx.procedureTentativeDate;
    }
  }

  void _initDefaultsForPatient(VisitRx visit, bool isOrtho) {
    if (_isInitializedForVisit) return;
    _isInitializedForVisit = true;
    _prefillVitalsFromVisit(visit);
  }

  void _prefillVitalsFromVisit(VisitRx visit, {bool onlyIfEmpty = false}) {
    final vitals = visit.vitals;
    if (vitals == null) return;

    void apply(TextEditingController ctrl, String? val) {
      final trimmed = val?.trim();
      if (trimmed == null || trimmed.isEmpty) return;
      if (onlyIfEmpty && ctrl.text.trim().isNotEmpty) return;
      ctrl.text = trimmed;
    }

    apply(_spo2Ctrl, vitals.spo2);
    apply(_pulseCtrl, vitals.pulse);
    apply(_bpCtrl, vitals.bp);
    apply(_tempCtrl, vitals.temperature);
    apply(_rrCtrl, vitals.rr);
    apply(_heightCtrl, vitals.height);
    apply(_weightCtrl, vitals.weight);

    final edema = vitals.pedalEdema?.trim();
    if (edema != null &&
        edema.isNotEmpty &&
        _pedalEdemaPresets.contains(edema) &&
        (!onlyIfEmpty || _selectedPedalEdema == 'Absent')) {
      _selectedPedalEdema = edema;
    }
  }

  @override
  void dispose() {
    _autosaveTimer?.cancel();
    _bellDebounceTimer?.cancel();
    _spo2Ctrl.dispose();
    _pulseCtrl.dispose();
    _bpCtrl.dispose();
    _tempCtrl.dispose();
    _rrCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();

    _romCtrl.dispose();
    _clinicalFindingsCtrl.dispose();

    _medicalHistoryCtrl.dispose();
    _surgicalHistoryCtrl.dispose();
    _familyHistoryCtrl.dispose();
    _menstrualHistoryCtrl.dispose();
    _obstetricHistoryCtrl.dispose();

    _chiefComplaintsCtrl.dispose();
    _diagnosisCtrl.dispose();
    _adviceCtrl.dispose();
    _followUpQtyCtrl.dispose();
    _customProcedureCtrl.dispose();
    _investigationsCtrl.dispose();

    _regFeeCtrl.dispose();
    _consultationFeeCtrl.dispose();
    _admissionFeeCtrl.dispose();
    _medicineFeeCtrl.dispose();
    _procedureFeeCtrl.dispose();
    _xrayFeeCtrl.dispose();
    _otherFeeCtrl.dispose();

    super.dispose();
  }

  void _startAutosaveTimer() {
    _autosaveTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted &&
          (_diagnosisCtrl.text.isNotEmpty ||
              _clinicalFindingsCtrl.text.isNotEmpty)) {
        setState(() {
          _lastSavedAt = DateTime.now();
        });
      }
    });
  }

  // ── Obstetric Math ─────────────────────────────────────────────────────────
  void _calculateObstetrics(DateTime lmp) {
    _lmpDate = lmp;
    _eddDate = lmp.add(const Duration(days: 280));

    final diffDays = DateTime.now().difference(lmp).inDays;
    if (diffDays >= 0) {
      final years = diffDays ~/ 365;
      final remDays = diffDays % 365;
      final weeks = remDays ~/ 7;
      final days = remDays % 7;
      _gestationalAge = years > 0
          ? '$years yr $weeks weeks $days days'
          : '$weeks weeks $days days';
    } else {
      _gestationalAge = '—';
    }
  }

  // ── Follow-Up Dynamic Date Calculator ─────────────────────────────────────
  DateTime get _computedFollowUpDate {
    if (_customFollowUpDate != null) return _customFollowUpDate!;
    final qty = int.tryParse(_followUpNumber) ?? 7;
    final now = DateTime.now();
    if (_followUpUnit == 'weeks') {
      return now.add(Duration(days: qty * 7));
    } else if (_followUpUnit == 'months') {
      return DateTime(now.year, now.month + qty, now.day);
    }
    return now.add(Duration(days: qty));
  }

  Future<void> _pickFollowUpDate() async {
    final now = DateTime.now();
    final initial = _computedFollowUpDate.isAfter(now)
        ? _computedFollowUpDate
        : now.add(const Duration(days: 7));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF034DA2),
              onPrimary: Colors.white,
              onSurface: Color(0xFF0F172A),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _customFollowUpDate = picked;
        final today = DateTime(now.year, now.month, now.day);
        final pickedDateOnly = DateTime(picked.year, picked.month, picked.day);
        final diffDays = pickedDateOnly.difference(today).inDays;
        _followUpNumber = diffDays > 0 ? '$diffDays' : '0';
        _followUpQtyCtrl.text = _followUpNumber;
        _followUpUnit = 'days';
      });
    }
  }

  String get _followUpFormattedLabel {
    final target = _computedFollowUpDate;
    final dayName = _getDayOfWeek(target.weekday);
    return '${RxFormatters.formatDateFull(target)}, $dayName';
  }

  String _getDayOfWeek(int day) {
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    return days[(day - 1) % 7];
  }

  // ── Auto Calculate Prescribed Medicine Charges ─────────────────────────────
  void _recalculateMedicineCharges() {
    double total = 0.0;
    for (final med in _prescribedMeds) {
      final days =
          int.tryParse(med.duration.replaceAll(RegExp(r'[^0-9]'), '')) ?? 5;
      final freq = _frequencyFactor(med.frequency);
      total += (med.pricePerUnit * freq * days);
    }
    _medicineFeeCtrl.text = total > 0 ? total.toStringAsFixed(0) : '0';
  }

  int _frequencyFactor(String freq) {
    if (freq == '1-0-1') return 2;
    if (freq == '1-1-1') return 3;
    if (freq == '1-0-0' || freq == '0-0-1' || freq == '0-1-0') return 1;
    if (freq == 'SOS') return 1;
    return 2;
  }

  double get _totalBillAmount {
    final reg = double.tryParse(_regFeeCtrl.text) ?? 0;
    final consult = double.tryParse(_consultationFeeCtrl.text) ?? 0;
    final adm = double.tryParse(_admissionFeeCtrl.text) ?? 0;
    final med = double.tryParse(_medicineFeeCtrl.text) ?? 0;
    final proc = double.tryParse(_procedureFeeCtrl.text) ?? 0;
    final xray = double.tryParse(_xrayFeeCtrl.text) ?? 0;
    final other = double.tryParse(_otherFeeCtrl.text) ?? 0;
    return reg + consult + adm + med + proc + xray + other;
  }

  // ── Save & Finalize Flows ──────────────────────────────────────────────────
  Future<void> _handleSave({
    required bool sendRx,
    required VisitRx visit,
  }) async {
    final doctor = ref.read(doctorSessionProvider);

    final rxId = _existingRxId ?? 'RX-${DateTime.now().millisecondsSinceEpoch}';

    final finalRx = PrescriptionRx(
      id: rxId,
      visitId: visit.id,
      patientId: visit.patientId,
      patientName: visit.patientName,
      patientPhone: visit.phone,
      patientAge: visit.ageLabel,
      patientGender: visit.gender,
      doctorId: doctor.id,
      doctorName: doctor.name,
      doctorSpecialty: doctor.specialtyTitle,
      doctorQualifications: doctor.qualification,
      doctorRegNo: doctor.registrationNumber,
      date: visit.date,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      status: sendRx ? PrescriptionStatus.sent : PrescriptionStatus.draft,
      sentAt: sendRx ? DateTime.now() : null,
      bp: _bpCtrl.text,
      pulse: _pulseCtrl.text,
      weight: _weightCtrl.text,
      temperature: _tempCtrl.text,
      spo2: _spo2Ctrl.text,
      chiefComplaints: _chiefComplaintsCtrl.text,
      diagnosis: _diagnosisCtrl.text,
      clinicalFindings: _clinicalFindingsCtrl.text,
      medicalHistory: _medicalHistoryCtrl.text,
      surgicalHistory: _surgicalHistoryCtrl.text,
      familyHistory: _familyHistoryCtrl.text,
      menstrualHistory: _menstrualHistoryCtrl.text,
      obstetricHistory: _obstetricHistoryCtrl.text,
      medicines: _prescribedMeds,
      investigationsAdvised: _investigationsCtrl.text.trim().isNotEmpty
          ? [_investigationsCtrl.text.trim()]
          : const [],
      procedureAdvised: _surgeryRecommended
          ? (_customProcedureCtrl.text.trim().isNotEmpty
                ? _customProcedureCtrl.text.trim()
                : _selectedProcedureName)
          : null,
      procedureTentativeDate: _surgeryRecommended ? _exactSurgeryDate : null,
      followUpDays: _hasFollowUp ? (int.tryParse(_followUpNumber) ?? 7) : null,
      followUpDate: _hasFollowUp ? _followUpFormattedLabel : null,
      dietInstructions: _adviceCtrl.text,
    );

    await CenterLoadingOverlay.run(
      context,
      () async {
        // 1. Save Prescription to repository
        await ref.read(prescriptionsRepositoryProvider).savePrescription(finalRx);

    // Fast-sync to patient side
    try {
      ref.read(prescriptionsProvider.notifier).loadForPatient(
            visit.phone,
            patientName: visit.patientName,
          );
    } catch (_) {}

    // Register follow-up for 1-day-prior Brevo email alert to ilarclinic@gmail.com
    if (_hasFollowUp && sendRx) {
      try {
        final fuDate = _computedFollowUpDate;
        await FollowUpReminderService.registerFollowUp(
          prescriptionId: finalRx.id,
          patientName: visit.patientName,
          patientPhone: visit.phone,
          doctorId: doctor.id,
          doctorName: doctor.name,
          followUpDate: fuDate,
          diagnosis: finalRx.diagnosis,
          notes: _adviceCtrl.text,
        );
      } catch (_) {}
    }

    // 2. If Surgery Advised, queue into Receptionist Surgeries
    if (_surgeryRecommended) {
      final procName = _customProcedureCtrl.text.trim().isNotEmpty
          ? _customProcedureCtrl.text.trim()
          : (_selectedProcedureName ?? 'Advised OT Procedure');

      await ref
          .read(surgeriesRepositoryProvider)
          .upsertFromDoctor(
            patientId: visit.patientId,
            patientName: visit.patientName,
            phone: visit.phone,
            doctorId: doctor.id,
            doctorName: doctor.name,
            visitId: visit.id,
            procedureName: procName,
            procedureType: _selectedProcedureTypes.isNotEmpty
                ? _selectedProcedureTypes.join(', ')
                : 'Minor',
            surgeryDate: _assignSurgeryToReceptionist
                ? null
                : _exactSurgeryDate,
            askReceptionistForDate:
                _assignSurgeryToReceptionist || _exactSurgeryDate == null,
            location: _surgeryLocation,
            notes: 'Scheduled from Doctor Consultation Studio',
          );
    }

    // 3. Queue 7-Item Bill to Receptionist Desk (only when billing is enabled)
    if (_billingEnabled) {
      final todayYMD = DateTime.now().toIso8601String().split('T')[0];
      final billId = await ref
          .read(billingServiceProvider)
          .generateNextBillId(todayYMD);

      final billItems = <BillLineItem>[
        BillLineItem(
          id: 'item_reg',
          category: BillCategory.registration,
          name: 'Registration Fee',
          amount: double.tryParse(_regFeeCtrl.text) ?? 100,
        ),
        BillLineItem(
          id: 'item_doc',
          category: BillCategory.consultation,
          name: 'Consultation Fee (${doctor.name})',
          amount:
              double.tryParse(_consultationFeeCtrl.text) ??
              doctor.defaultConsultationFee,
        ),
        if ((double.tryParse(_admissionFeeCtrl.text) ?? 0) > 0)
          BillLineItem(
            id: 'item_adm',
            category: BillCategory.others,
            name: 'Admission Charges',
            amount: double.tryParse(_admissionFeeCtrl.text)!,
          ),
        if ((double.tryParse(_medicineFeeCtrl.text) ?? 0) > 0)
          BillLineItem(
            id: 'item_med',
            category: BillCategory.medicine,
            name: 'Prescribed Medications Charges',
            amount: double.tryParse(_medicineFeeCtrl.text)!,
          ),
        if ((double.tryParse(_procedureFeeCtrl.text) ?? 0) > 0)
          BillLineItem(
            id: 'item_prc',
            category: BillCategory.procedure,
            name: 'Clinical Procedure Fee',
            amount: double.tryParse(_procedureFeeCtrl.text)!,
          ),
        if ((double.tryParse(_xrayFeeCtrl.text) ?? 0) > 0)
          BillLineItem(
            id: 'item_xry',
            category: BillCategory.xray,
            name: 'X-Ray / Imaging Fee',
            amount: double.tryParse(_xrayFeeCtrl.text)!,
          ),
        if ((double.tryParse(_otherFeeCtrl.text) ?? 0) > 0)
          BillLineItem(
            id: 'item_oth',
            category: BillCategory.others,
            name: 'Other Clinic Services',
            amount: double.tryParse(_otherFeeCtrl.text)!,
          ),
      ];

      final newBill = BillRx(
        id: billId,
        visitId: visit.id,
        prescriptionId: finalRx.id,
        patientId: visit.patientId,
        patientName: visit.patientName,
        patientPhone: visit.phone,
        doctorName: doctor.name,
        doctorSpecialty: doctor.specialtyTitle,
        date: todayYMD,
        items: billItems,
        totalAmount: _totalBillAmount,
        paymentStatus: PaymentStatus.pending,
        isPreConsultation: false,
        isSeenByReceptionist: false,
        createdAt: DateTime.now(),
        createdByRole: 'doctor',
        billSource: 'rx_generated',
        reviewStatus: 'none',
        storedInPatient: true,
      );

      final allBills = ref.read(billsStreamProvider).value ?? [];
      final existingBill = allBills.where((b) {
        return b.visitId == visit.id ||
            (b.patientId == visit.patientId &&
                b.date == todayYMD &&
                b.paymentStatus == PaymentStatus.pending);
      }).firstOrNull;

      if (existingBill != null) {
        await ref
            .read(billingServiceProvider)
            .updateItems(existingBill.id, billItems);
      } else {
        await ref.read(billingServiceProvider).createBill(newBill);
      }
    }

    // 4. Mark Consultation Completed (syncs both /visits and linked /appointments)
    await ref
        .read(visitsRepositoryProvider)
        .complete(visit.id, hasPrescription: true);

    // 5. Dispatch real-time notification to Patient and Receptionist via ClinicNotificationService
    try {
      await ClinicNotificationService.onRxIssued(
        prescriptionId: finalRx.id,
        visitId: visit.id,
        patientName: visit.patientName,
        patientPhone: visit.phone,
        doctorId: doctor.id,
        doctorName: doctor.name,
        notifyPatient: sendRx,
        includeBillingNotification: _billingEnabled,
      );

      await ClinicNotificationService.onConsultationCompleted(
        visitId: visit.id,
        patientPhone: visit.phone,
        patientName: visit.patientName,
        doctorName: doctor.name,
      );
    } catch (e) {
      debugPrint('Rx notification dispatch notice: $e');
    }
      },
      message: sendRx ? 'Sending prescription...' : 'Saving draft...',
    );

    if (mounted) {
      final snackMessage = sendRx
          ? (_billingEnabled
                ? 'Prescription finalized, bill queued, and sent to ${visit.patientName}!'
                : 'Prescription finalized and sent to ${visit.patientName} (billing off).')
          : (_billingEnabled
                ? 'Draft prescription saved successfully!'
                : 'Draft prescription saved (without billing).');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(snackMessage),
          backgroundColor: const Color(0xFF10B981),
        ),
      );
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final doctor = ref.watch(doctorSessionProvider);
    final allVisits = ref.watch(visitsStreamProvider).value ?? [];
    final allMedicines = ref.watch(allMedicinesWithCatalogueProvider);
    final activeBell = ref.watch(activeBellCallStreamProvider).value;
    final isDesktop = RxBreakpoints.isDesktop(context);
    final isPhone = RxBreakpoints.isPhone(context);

    final visit = allVisits.where((v) => v.id == widget.visitId).firstOrNull;

    if (visit == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Prescription Studio')),
        body: const Center(child: Text('Visit session not found')),
      );
    }

    final isGynae = doctor.specialtyGroup == 'gynae';
    final isOrtho = doctor.specialtyGroup == 'ortho';

    final allPrescriptions = ref.watch(prescriptionsStreamProvider).value ?? [];
    final patientPrescriptions = allPrescriptions
        .where((p) => p.patientId == visit.patientId)
        .toList();
    patientPrescriptions.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    // Populate patient defaults & pre-fill existing Rx if editing
    final existingRx = allPrescriptions.where((p) => p.visitId == visit.id).firstOrNull ??
        patientPrescriptions.where((p) => p.date == visit.date).firstOrNull;
    if (existingRx != null) {
      _populateFromExistingRx(existingRx, visit);
    } else {
      _initDefaultsForPatient(visit, isOrtho);
    }

    return Scaffold(
      backgroundColor: RxTokens.canvasBg,
      body: SafeArea(
        child: Column(
          children: [
            // ── Top Navigation Bar with Back Arrow ──────────────────────────
            Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: Color(0xFF0F172A),
                    ),
                    tooltip: 'Back to Appointments',
                    onPressed: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/doctor/appointments');
                      }
                    },
                  ),
                  if (!isPhone) ...[
                    Text(
                      'Prescription Studio',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Token #${visit.tokenNo} · ${visit.patientName}',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF034DA2),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildCallBellButton(activeBell),
                  if (_lastSavedAt != null && !isPhone) ...[
                    const SizedBox(width: 14),
                    Row(
                      children: [
                        const Icon(
                          Icons.check_circle_outline_rounded,
                          size: 14,
                          color: Color(0xFF10B981),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Draft saved ${RxFormatters.formatTime(_lastSavedAt!)}',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // ── Main Body Split ─────────────────────────────────────────────
            Expanded(
              child: isDesktop
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Left Pane: Clinical Form Entry
                        Expanded(
                          flex: 11,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 20,
                            ),
                            child: _buildPrescriptionForm(
                              doctor,
                              visit,
                              isGynae,
                              isOrtho,
                              allMedicines,
                            ),
                          ),
                        ),
                        // Vertical Divider
                        Container(width: 1, color: const Color(0xFFCBD5E1)),
                        // Right Pane: Letterhead Preview & Old Rx Reference
                        Expanded(
                          flex: 10,
                          child: Container(
                            color: const Color(0xFFD4DBE4),
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildPreviewHeaderBar(
                                  visit,
                                  patientPrescriptions,
                                ),
                                const SizedBox(height: 12),
                                Expanded(
                                  child: SingleChildScrollView(
                                    child: _selectedPreviousRxId == null
                                        ? _buildLiveLetterheadPreview(
                                            doctor,
                                            visit,
                                          )
                                        : _buildPreviousRxPreview(
                                            patientPrescriptions,
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: _buildPrescriptionForm(
                        doctor,
                        visit,
                        isGynae,
                        isOrtho,
                        allMedicines,
                      ),
                    ),
            ),

            // ── Sticky Clean Action Footer ──────────────────────────────────
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 24 : 14,
                vertical: isDesktop ? 12 : 10,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              child: SafeArea(
                top: false,
                child: isDesktop
                    ? Row(
                        children: [
                          if (_billingEnabled) ...[
                            Text(
                              'Estimated bill ',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                            Text(
                              '₹${_totalBillAmount.toStringAsFixed(0)}',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF034DA2),
                              ),
                            ),
                          ] else
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: const Color(0xFFCBD5E1),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.receipt_long_outlined,
                                    size: 14,
                                    color: Color(0xFF64748B),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Billing: Off',
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const Spacer(),
                          // Button 1: Save Draft
                          OutlinedButton(
                            onPressed: () =>
                                _handleSave(sendRx: false, visit: visit),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF034DA2),
                              side: const BorderSide(color: Color(0xFFCBD5E1)),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: Text(
                              'Save draft',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          // Button 2: Save & Send Rx
                          ElevatedButton(
                            onPressed: () =>
                                _handleSave(sendRx: true, visit: visit),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF034DA2),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: Text(
                              'Save & send Rx',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _billingEnabled
                                    ? Wrap(
                                        spacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            'Estimated bill',
                                            style: GoogleFonts.inter(
                                              fontSize: 12,
                                              color: const Color(0xFF64748B),
                                            ),
                                          ),
                                          Text(
                                            '₹${_totalBillAmount.toStringAsFixed(0)}',
                                            style: GoogleFonts.inter(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                              color: const Color(0xFF034DA2),
                                            ),
                                          ),
                                        ],
                                      )
                                    : Align(
                                        alignment: Alignment.centerLeft,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF1F5F9),
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                            border: Border.all(
                                              color: const Color(0xFFCBD5E1),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.receipt_long_outlined,
                                                size: 13,
                                                color: Color(0xFF64748B),
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                'Billing: Off',
                                                style: GoogleFonts.inter(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: const Color(
                                                    0xFF64748B,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                height: 34,
                                child: OutlinedButton.icon(
                                  onPressed: () => _showMobilePreviewDialog(
                                    doctor,
                                    visit,
                                    patientPrescriptions,
                                  ),
                                  icon: const Icon(
                                    Icons.visibility_outlined,
                                    size: 14,
                                  ),
                                  label: Text(
                                    'Live Rx Preview',
                                    style: GoogleFonts.inter(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFF034DA2),
                                    side: const BorderSide(
                                      color: Color(0xFF93C5FD),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 40,
                                  child: OutlinedButton(
                                    onPressed: () => _handleSave(
                                      sendRx: false,
                                      visit: visit,
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFF034DA2),
                                      side: const BorderSide(
                                        color: Color(0xFFCBD5E1),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: Text(
                                      'Save draft',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: SizedBox(
                                  height: 40,
                                  child: ElevatedButton(
                                    onPressed: () => _handleSave(
                                      sendRx: true,
                                      visit: visit,
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF034DA2),
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: Text(
                                      'Save & send Rx',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Left Side: Prescription Form Entry ────────────────────────────────────
  Widget _buildPrescriptionForm(
    dynamic doctor,
    VisitRx visit,
    bool isGynae,
    bool isOrtho,
    List<MedicineRx> allMeds,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Patient Header ──────────────────────────────────────────────────
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  visit.patientName,
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${visit.ageLabel}, ${visit.gender} · Token ${visit.tokenNo}',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
            Text(
              RxFormatters.formatDateFull(DateTime.now()),
              style: GoogleFonts.inter(
                fontSize: 12,
                color: const Color(0xFF64748B),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // ── 1. Vitals Section ───────────────────────────────────────────────
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(child: _buildSectionTitle('Vitals')),
            if (visit.vitals?.hasAnyValue == true)
              Padding(
                padding: const EdgeInsets.only(bottom: 6.0),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.verified_user_outlined,
                        size: 12,
                        color: Color(0xFF034DA2),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        (visit.vitals!.recordedBy?.isNotEmpty == true)
                            ? 'Pre-filled by ${visit.vitals!.recordedBy}'
                            : 'Pre-filled from reception',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF034DA2),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        RxCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // Row 1: SpO2, Pulse, BP, Temp, RR
              Row(
                children: [
                  Expanded(child: _buildInput('SpO2 (%)', _spo2Ctrl)),
                  const SizedBox(width: 10),
                  Expanded(child: _buildInput('Pulse (bpm)', _pulseCtrl)),
                  const SizedBox(width: 10),
                  Expanded(child: _buildInput('BP (mmHg)', _bpCtrl)),
                  const SizedBox(width: 10),
                  Expanded(child: _buildInput('Temp (°F)', _tempCtrl)),
                  const SizedBox(width: 10),
                  Expanded(child: _buildInput('RR (/min)', _rrCtrl)),
                ],
              ),
              const SizedBox(height: 12),
              // Row 2: Height, Weight, Pedal Edema
              Row(
                children: [
                  Expanded(
                    child: _buildInput('Height (cm)', _heightCtrl, hint: '—'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildInput('Weight (kg)', _weightCtrl, hint: '—'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pedal edema',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: const Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedPedalEdema,
                              isExpanded: true,
                              items: _pedalEdemaPresets.map((e) {
                                return DropdownMenuItem(
                                  value: e,
                                  child: Text(
                                    e,
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      color: const Color(0xFF1E293B),
                                    ),
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedPedalEdema = val);
                                }
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // ── 2. Joint Examination (Ortho) ────────────────────────────────────
        if (isOrtho) ...[
          _buildSectionTitle('Joint examination'),
          RxCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Joint involved',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: const Color(0xFF64748B),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        height: 38,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedJoint,
                            isExpanded: true,
                            items: const [
                              DropdownMenuItem(
                                value: 'Right knee',
                                child: Text('Right knee'),
                              ),
                              DropdownMenuItem(
                                value: 'Left knee',
                                child: Text('Left knee'),
                              ),
                              DropdownMenuItem(
                                value: 'Bilateral knees',
                                child: Text('Bilateral knees'),
                              ),
                              DropdownMenuItem(
                                value: 'Right shoulder',
                                child: Text('Right shoulder'),
                              ),
                              DropdownMenuItem(
                                value: 'Left shoulder',
                                child: Text('Left shoulder'),
                              ),
                              DropdownMenuItem(
                                value: 'Lumbar spine',
                                child: Text('Lumbar spine'),
                              ),
                              DropdownMenuItem(
                                value: 'Cervical spine',
                                child: Text('Cervical spine'),
                              ),
                              DropdownMenuItem(
                                value: 'Right ankle',
                                child: Text('Right ankle'),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedJoint = val);
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: _buildInput('Range of motion', _romCtrl),
                ),
                const SizedBox(width: 10),
                // Swelling Pill
                InkWell(
                  onTap: () => setState(() => _jointSwelling = !_jointSwelling),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: _jointSwelling
                          ? const Color(0xFFEFF6FF)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _jointSwelling
                            ? const Color(0xFF034DA2)
                            : const Color(0xFFCBD5E1),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _jointSwelling ? '✓ Swelling' : 'Swelling',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _jointSwelling
                            ? const Color(0xFF034DA2)
                            : const Color(0xFF64748B),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Tenderness Pill
                InkWell(
                  onTap: () =>
                      setState(() => _jointTenderness = !_jointTenderness),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: _jointTenderness
                          ? const Color(0xFFEFF6FF)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _jointTenderness
                            ? const Color(0xFF034DA2)
                            : const Color(0xFFCBD5E1),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _jointTenderness ? '✓ Tenderness' : 'Tenderness',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _jointTenderness
                            ? const Color(0xFF034DA2)
                            : const Color(0xFF64748B),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        // ── 3. Obstetric Details (Gynae) ────────────────────────────────────
        if (isGynae) ...[
          _buildSectionTitle('Obstetric details'),
          RxCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _lmpDate ?? DateTime.now(),
                            firstDate: DateTime.now().subtract(
                              const Duration(days: 300),
                            ),
                            lastDate: DateTime.now(),
                          );
                          if (picked != null) {
                            setState(() => _calculateObstetrics(picked));
                          }
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'LMP Date',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              height: 38,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                ),
                              ),
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _lmpDate != null
                                    ? RxFormatters.formatDateFull(_lmpDate!)
                                    : 'Pick LMP',
                                style: GoogleFonts.inter(fontSize: 12.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'EDD (Auto)',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            height: 38,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFBBF7D0),
                              ),
                            ),
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _eddDate != null
                                  ? RxFormatters.formatDateFull(_eddDate!)
                                  : 'Auto computed',
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                color: const Color(0xFF15803D),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Gestational Age',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            height: 38,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFBFDBFE),
                              ),
                            ),
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _gestationalAge ?? '—',
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                color: const Color(0xFF034DA2),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _buildDigitDD(
                      'G',
                      _gravida,
                      (v) => setState(() => _gravida = v),
                    ),
                    const SizedBox(width: 8),
                    _buildDigitDD('P', _para, (v) => setState(() => _para = v)),
                    const SizedBox(width: 8),
                    _buildDigitDD(
                      'L',
                      _living,
                      (v) => setState(() => _living = v),
                    ),
                    const SizedBox(width: 8),
                    _buildDigitDD(
                      'A',
                      _abortions,
                      (v) => setState(() => _abortions = v),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        // ── 3. Chief Complaints ──────────────────────────────────────────────
        _buildSectionTitle('Chief complaints'),
        RxCard(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _chiefComplaintsCtrl,
            maxLines: 2,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            onChanged: (_) => setState(() {}),
            style: GoogleFonts.inter(
              fontSize: 13,
              color: const Color(0xFF1E293B),
            ),
            decoration: const InputDecoration(
              hintText: 'e.g. Pain in right knee for 3 weeks, morning stiffness, difficulty climbing stairs...',
              border: InputBorder.none,
              isDense: true,
            ),
          ),
        ),
        const SizedBox(height: 16),

        // ── 4. Clinical Examination ─────────────────────────────────────────
        _buildSectionTitle('Clinical examination'),
        RxCard(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _clinicalFindingsCtrl,
            maxLines: 2,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            onChanged: (_) => setState(() {}),
            style: GoogleFonts.inter(
              fontSize: 13,
              color: const Color(0xFF1E293B),
            ),
            decoration: const InputDecoration(
              hintText: 'Enter clinical examination findings...',
              border: InputBorder.none,
              isDense: true,
            ),
          ),
        ),
        const SizedBox(height: 16),

        // ── 5. History ───────────────────────────────────────────────────────
        _buildSectionTitle('History'),
        RxCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildInput(
                'Medical',
                _medicalHistoryCtrl,
                hint: 'e.g. Hypertension, Diabetes, Asthma...',
              ),
              const SizedBox(height: 10),
              _buildInput(
                'Surgical',
                _surgicalHistoryCtrl,
                hint: 'e.g. Previous surgeries, None...',
              ),
              const SizedBox(height: 10),
              _buildInput(
                'Family',
                _familyHistoryCtrl,
                hint: 'e.g. CAD, Genetic history, None...',
              ),
              if (isGynae) ...[
                const SizedBox(height: 10),
                _buildInput(
                  'Menstrual',
                  _menstrualHistoryCtrl,
                  hint: 'e.g. Regular 28-day cycle, LMP, Dysmenorrhea...',
                ),
                const SizedBox(height: 10),
                _buildInput(
                  'Obstetric',
                  _obstetricHistoryCtrl,
                  hint: 'e.g. Previous pregnancies, LSCS, Normal delivery...',
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // ── 6. Medications Table ────────────────────────────────────────────
        _buildSectionTitle('Medications'),
        RxCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Column Headers (Desktop/Tablet only; mobile uses 2-row cards)
              if (!RxBreakpoints.isPhone(context))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8.0, left: 4),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 4,
                        child: Text(
                          'Medicine',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: const Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Dose',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: const Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 3,
                        child: Text(
                          'Timing',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: const Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Days',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: const Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 24),
                    ],
                  ),
                ),

              // Rows
              ..._prescribedMeds.asMap().entries.map((entry) {
                final idx = entry.key;
                final med = entry.value;
                final isPhone = RxBreakpoints.isPhone(context);

                final nameBox = Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    med.brandName.startsWith('Tab') ||
                            med.brandName.startsWith('Cap')
                        ? med.brandName
                        : '${med.form} ${med.brandName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1E293B),
                    ),
                  ),
                );

                final doseDropdown = Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _doseOptions.contains(med.frequency)
                          ? med.frequency
                          : _doseOptions.first,
                      isExpanded: true,
                      icon: const Icon(
                        Icons.arrow_drop_down,
                        size: 16,
                        color: Color(0xFF64748B),
                      ),
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1E293B),
                      ),
                      items: _doseOptions.map((opt) {
                        return DropdownMenuItem(
                          value: opt,
                          child: Text(
                            opt,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _prescribedMeds[idx] = med.copyWith(frequency: val);
                            _recalculateMedicineCharges();
                          });
                        }
                      },
                    ),
                  ),
                );

                final timingDropdown = Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _timingOptions.contains(med.timing)
                          ? med.timing
                          : _timingOptions.first,
                      isExpanded: true,
                      icon: const Icon(
                        Icons.arrow_drop_down,
                        size: 16,
                        color: Color(0xFF64748B),
                      ),
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF1E293B),
                      ),
                      items: _timingOptions.map((opt) {
                        return DropdownMenuItem(
                          value: opt,
                          child: Text(
                            opt,
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _prescribedMeds[idx] = med.copyWith(
                              foodRelation: val,
                            );
                          });
                        }
                      },
                    ),
                  ),
                );

                final daysDropdown = Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: () {
                        final dStr = med.duration.contains('day')
                            ? med.duration
                            : '${med.duration} days';
                        return _daysOptions.contains(dStr)
                            ? dStr
                            : _daysOptions[1];
                      }(),
                      isExpanded: true,
                      icon: const Icon(
                        Icons.arrow_drop_down,
                        size: 16,
                        color: Color(0xFF64748B),
                      ),
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1E293B),
                      ),
                      items: _daysOptions.map((opt) {
                        final numOnly = opt.replaceAll(RegExp(r'[^0-9]'), '');
                        return DropdownMenuItem(
                          value: opt,
                          child: Text(
                            '$numOnly d',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _prescribedMeds[idx] = med.copyWith(duration: val);
                            _recalculateMedicineCharges();
                          });
                        }
                      },
                    ),
                  ),
                );

                final deleteBtn = IconButton(
                  icon: const Icon(
                    Icons.close,
                    size: 16,
                    color: Color(0xFF94A3B8),
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  onPressed: () {
                    setState(() {
                      _prescribedMeds.removeAt(idx);
                      _recalculateMedicineCharges();
                    });
                  },
                );

                if (isPhone) {
                  // Mobile 2-row layout: Row 1 = Tablet Name + Days (+ Remove), Row 2 = Dose + Timing
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFCFDFE),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(child: nameBox),
                            const SizedBox(width: 8),
                            SizedBox(width: 72, child: daysDropdown),
                            const SizedBox(width: 4),
                            deleteBtn,
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(flex: 2, child: doseDropdown),
                            const SizedBox(width: 8),
                            Expanded(flex: 3, child: timingDropdown),
                          ],
                        ),
                      ],
                    ),
                  );
                }

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Row(
                    children: [
                      Expanded(flex: 4, child: nameBox),
                      const SizedBox(width: 8),
                      Expanded(flex: 2, child: doseDropdown),
                      const SizedBox(width: 8),
                      Expanded(flex: 3, child: timingDropdown),
                      const SizedBox(width: 8),
                      Expanded(flex: 2, child: daysDropdown),
                      deleteBtn,
                    ],
                  ),
                );
              }),

              // Autocomplete Add Row (when active)
              if (_showAddMedDropdown) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 6.0, bottom: 8.0),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: Autocomplete<MedicineRx>(
                      optionsBuilder: (textEditingValue) {
                        final q = textEditingValue.text.trim().toLowerCase();
                        if (q.isEmpty) {
                          return allMeds.take(10);
                        }
                        final startsWith = <MedicineRx>[];
                        final contains = <MedicineRx>[];
                        for (final m in allMeds) {
                          final b = m.brandName.toLowerCase();
                          final g = m.genericName.toLowerCase();
                          if (medicineTextMatches(b, q, prefixOnly: true) ||
                              medicineTextMatches(g, q, prefixOnly: true)) {
                            startsWith.add(m);
                            if (startsWith.length >= 25) break;
                          } else if (contains.length < 25 &&
                              (medicineTextMatches(b, q, prefixOnly: false) ||
                                  medicineTextMatches(
                                    g,
                                    q,
                                    prefixOnly: false,
                                  ))) {
                            contains.add(m);
                          }
                        }
                        return [...startsWith, ...contains].take(25);
                      },
                      displayStringForOption: (m) =>
                          '${m.form}. ${m.brandName} (${m.strength})',
                      onSelected: (MedicineRx selected) {
                        final defaultFreq =
                            (selected.defaultFrequency.isNotEmpty &&
                                selected.defaultFrequency != 'As prescribed')
                            ? selected.defaultFrequency
                            : '1-0-1';
                        final defaultDur =
                            (selected.defaultDuration.isNotEmpty &&
                                selected.defaultDuration != 'As prescribed')
                            ? selected.defaultDuration
                            : '5 days';
                        final defaultFood =
                            (selected.defaultFoodRelation.isNotEmpty &&
                                selected.defaultFoodRelation != 'As directed')
                            ? selected.defaultFoodRelation
                            : 'After food';
                        final defaultDose =
                            (selected.defaultDosage.isNotEmpty &&
                                selected.defaultDosage != 'As prescribed')
                            ? selected.defaultDosage
                            : '1 tablet';

                        setState(() {
                          _prescribedMeds.add(
                            PrescribedMedicineRx(
                              id: selected.id,
                              drugName:
                                  '${selected.form}. ${selected.brandName} ${selected.strength}',
                              genericComposition: selected.genericName,
                              form: selected.form,
                              strength: selected.strength,
                              frequency: defaultFreq,
                              duration: defaultDur,
                              foodRelation: defaultFood,
                              dosage: defaultDose,
                              pricePerUnit: selected.pricePerUnit,
                            ),
                          );
                          _showAddMedDropdown = false;
                          _recalculateMedicineCharges();
                        });
                      },
                      fieldViewBuilder:
                          (context, controller, focusNode, onFieldSubmitted) {
                            return TextField(
                              controller: controller,
                              focusNode: focusNode,
                              autofocus: true,
                              style: GoogleFonts.inter(fontSize: 12.5),
                              decoration: const InputDecoration(
                                hintText: 'Search medication from pharmacy formulary...',
                                border: InputBorder.none,
                                isDense: true,
                                prefixIcon: Icon(Icons.search, size: 16),
                              ),
                            );
                          },
                    ),
                  ),
                ),
              ],

              // + Add medicine button
              TextButton.icon(
                icon: const Icon(Icons.add, size: 15, color: Color(0xFF034DA2)),
                label: Text(
                  'Add medicine',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF034DA2),
                  ),
                ),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 32),
                ),
                onPressed: () {
                  setState(() => _showAddMedDropdown = !_showAddMedDropdown);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // ── 7. Investigations Advised ───────────────────────────────────────
        _buildInvestigationsSection(),

        // ── 8. Surgical / OT Recommendations ────────────────────────────────
        _buildSurgicalRecommendationSection(),

        // ── 9. Next Follow-Up ───────────────────────────────────────────────
        _buildFollowUpSection(),

        // ── 10. Advice & Instructions ───────────────────────────────────────
        _buildAdviceSection(),

        // ── 11. Billing Breakdown ───────────────────────────────────────────
        _buildBillingSection(doctor, isOrtho),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildSurgicalRecommendationSection() {
    final types = const ['Minor', 'Major', 'Elective', 'Emergency'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('Surgical / OT Recommendation'),
        RxCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Switch toggle row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Icon(
                          Icons.medical_services_outlined,
                          size: 18,
                          color: _surgeryRecommended
                              ? const Color(0xFF034DA2)
                              : const Color(0xFF64748B),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Recommend OT / Surgical Procedure',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Switch.adaptive(
                    value: _surgeryRecommended,
                    activeTrackColor: const Color(0xFF034DA2),
                    onChanged: (val) {
                      setState(() {
                        _surgeryRecommended = val;
                        if (!val) {
                          _selectedProcedureName = null;
                          _customProcedureCtrl.clear();
                        }
                      });
                    },
                  ),
                ],
              ),
              if (_surgeryRecommended) ...[
                const Divider(height: 24, color: Color(0xFFE2E8F0)),

                // 1. Surgical Procedure Name
                Text(
                  'Surgical Procedure Name',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _customProcedureCtrl,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1E293B),
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'e.g. Total Knee Replacement, Diagnostic Laparoscopy...',
                    hintStyle: const TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 12.5,
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(
                        color: Color(0xFF034DA2),
                        width: 1.5,
                      ),
                    ),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 14),

                // 2. Type of Procedure (Minor, Major, Elective, Emergency)
                Text(
                  'Type of Procedure (can choose more than one):',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: types.map((t) => _buildProcTypeChip(t)).toList(),
                ),
                const SizedBox(height: 16),

                // 3. Date Options (2 Options: Set date by ourself / Ask receptionist)
                Text(
                  'Surgery Date Scheduling:',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 6),
                Builder(
                  builder: (context) {
                    final isPhone = RxBreakpoints.isPhone(context);
                    final askCard = InkWell(
                      onTap: () {
                        setState(() {
                          _assignSurgeryToReceptionist = true;
                        });
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: _assignSurgeryToReceptionist
                              ? const Color(0xFFEFF6FF)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _assignSurgeryToReceptionist
                                ? const Color(0xFF034DA2)
                                : const Color(0xFFCBD5E1),
                            width: _assignSurgeryToReceptionist ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _assignSurgeryToReceptionist
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              size: 16,
                              color: _assignSurgeryToReceptionist
                                  ? const Color(0xFF034DA2)
                                  : const Color(0xFF94A3B8),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Ask receptionist to set the date',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: _assignSurgeryToReceptionist
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: _assignSurgeryToReceptionist
                                      ? const Color(0xFF034DA2)
                                      : const Color(0xFF334155),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                    final selfCard = InkWell(
                      onTap: () {
                        setState(() {
                          _assignSurgeryToReceptionist = false;
                          _exactSurgeryDate ??= DateTime.now().add(
                            const Duration(days: 2),
                          );
                        });
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: !_assignSurgeryToReceptionist
                              ? const Color(0xFFEFF6FF)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: !_assignSurgeryToReceptionist
                                ? const Color(0xFF034DA2)
                                : const Color(0xFFCBD5E1),
                            width: !_assignSurgeryToReceptionist ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              !_assignSurgeryToReceptionist
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              size: 16,
                              color: !_assignSurgeryToReceptionist
                                  ? const Color(0xFF034DA2)
                                  : const Color(0xFF94A3B8),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Set date by ourself',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: !_assignSurgeryToReceptionist
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: !_assignSurgeryToReceptionist
                                      ? const Color(0xFF034DA2)
                                      : const Color(0xFF334155),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                    if (isPhone) {
                      return Column(
                        children: [
                          askCard,
                          const SizedBox(height: 8),
                          selfCard,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: askCard),
                        const SizedBox(width: 10),
                        Expanded(child: selfCard),
                      ],
                    );
                  },
                ),
                if (!_assignSurgeryToReceptionist) ...[
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate:
                            _exactSurgeryDate ??
                            DateTime.now().add(const Duration(days: 2)),
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (picked != null) {
                        setState(() => _exactSurgeryDate = picked);
                      }
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF93C5FD)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.calendar_month_outlined,
                            size: 16,
                            color: Color(0xFF034DA2),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              _exactSurgeryDate != null
                                  ? 'Selected Date: ${RxFormatters.formatDateFull(_exactSurgeryDate!)}'
                                  : 'Choose surgery date',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF034DA2),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),

                // 4. Surgery Location (Clinic's Location)
                Text(
                  'Surgery Location:',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: Color(0xFF034DA2),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _surgeryLocations.contains(_surgeryLocation)
                                ? _surgeryLocation
                                : _surgeryLocations.first,
                            isExpanded: true,
                            icon: const Icon(
                              Icons.arrow_drop_down,
                              color: Color(0xFF64748B),
                            ),
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1E293B),
                            ),
                            items: _surgeryLocations.map((loc) {
                              return DropdownMenuItem(
                                value: loc,
                                child: Text(
                                  loc,
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF1E293B),
                                  ),
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _surgeryLocation = val);
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildProcTypeChip(String type) {
    final isSelected = _selectedProcedureTypes.contains(type);
    return InkWell(
      onTap: () {
        setState(() {
          if (isSelected) {
            _selectedProcedureTypes.remove(type);
          } else {
            _selectedProcedureTypes.add(type);
          }
        });
      },
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF034DA2) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF034DA2)
                : const Color(0xFFCBD5E1),
          ),
        ),
        child: Text(
          type,
          style: GoogleFonts.inter(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  Widget _buildFollowUpSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildSectionTitle('Next follow-up'),
            if (_hasFollowUp)
              InkWell(
                onTap: () {
                  setState(() {
                    _hasFollowUp = false;
                  });
                },
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: Color(0xFFEF4444),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Remove follow-up',
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFEF4444),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (!_hasFollowUp)
          RxCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                const Icon(
                  Icons.event_busy_rounded,
                  size: 18,
                  color: Color(0xFF64748B),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'No follow-up date specified for this prescription',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Add follow-up date'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF034DA2),
                    textStyle: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: () {
                    setState(() {
                      _hasFollowUp = true;
                    });
                  },
                ),
              ],
            ),
          )
        else
          RxCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Row 1: Formatted date label + Calendar picker button
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          const Icon(
                            Icons.event_available_rounded,
                            size: 15,
                            color: Color(0xFF034DA2),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              _followUpFormattedLabel,
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF1E293B),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Calendar Selection Button
                    InkWell(
                      onTap: _pickFollowUpDate,
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.calendar_month_outlined,
                              size: 13,
                              color: Color(0xFF034DA2),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Calendar',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF034DA2),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Row 2: Manual integer enter option + Unit dropdown + Preset chips
                Row(
                  children: [
                    // Manual integer input
                    Container(
                      width: 48,
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      alignment: Alignment.center,
                      child: TextField(
                        controller: _followUpQtyCtrl,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1E293B),
                        ),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                        onChanged: (val) {
                          setState(() {
                            _customFollowUpDate = null;
                            _followUpNumber = val.trim().isEmpty
                                ? '0'
                                : val.trim();
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Unit dropdown
                    Container(
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _followUpUnit,
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF1E293B),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'days',
                              child: Text('days'),
                            ),
                            DropdownMenuItem(
                              value: 'weeks',
                              child: Text('weeks'),
                            ),
                            DropdownMenuItem(
                              value: 'months',
                              child: Text('months'),
                            ),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setState(() {
                                _customFollowUpDate = null;
                                _followUpUnit = val;
                              });
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Presets
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildFollowUpPresetChip('3d', '3', 'days'),
                            const SizedBox(width: 4),
                            _buildFollowUpPresetChip('7d', '7', 'days'),
                            const SizedBox(width: 4),
                            _buildFollowUpPresetChip('10d', '10', 'days'),
                            const SizedBox(width: 4),
                            _buildFollowUpPresetChip('15d', '15', 'days'),
                            const SizedBox(width: 4),
                            _buildFollowUpPresetChip('1m', '1', 'months'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildAdviceSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('Advice & Instructions'),
        RxCard(
          padding: const EdgeInsets.all(14),
          child: TextField(
            controller: _adviceCtrl,
            minLines: 3,
            maxLines: 5,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            onChanged: (_) => setState(() {}),
            style: GoogleFonts.inter(
              fontSize: 13,
              color: const Color(0xFF1E293B),
              height: 1.4,
            ),
            decoration: const InputDecoration(
              hintText: 'e.g. Regular knee exercises, avoid squatting & sitting cross-legged, take medications after meals...',
              hintStyle: TextStyle(color: Color(0xFF94A3B8)),
              border: InputBorder.none,
              isDense: true,
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildInvestigationsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('Investigations advised'),
        RxCard(
          padding: const EdgeInsets.all(14),
          child: TextField(
            controller: _investigationsCtrl,
            maxLines: 2,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            onChanged: (_) => setState(() {}),
            style: GoogleFonts.inter(
              fontSize: 13,
              color: const Color(0xFF1E293B),
            ),
            decoration: const InputDecoration(
              hintText:
                  'e.g. X-Ray Right Knee Standing AP/Lat, CBC, USG Pelvis...',
              border: InputBorder.none,
              isDense: true,
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildBillingSection(dynamic doctor, bool isOrtho) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(child: _buildSectionTitle('Billing breakdown')),
            Padding(
              padding: const EdgeInsets.only(bottom: 6.0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_billingEnabled) ...[
                    Text(
                      '₹${_totalBillAmount.toStringAsFixed(0)}',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF034DA2),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    _billingEnabled ? 'On' : 'Off',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _billingEnabled
                          ? const Color(0xFF034DA2)
                          : const Color(0xFF64748B),
                    ),
                  ),
                  SizedBox(
                    height: 28,
                    child: Transform.scale(
                      scale: 0.8,
                      child: Switch.adaptive(
                        key: const Key('rx_billing_toggle_switch'),
                        value: _billingEnabled,
                        activeTrackColor: const Color(0xFF034DA2),
                        onChanged: (val) =>
                            setState(() => _billingEnabled = val),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (!_billingEnabled)
          RxCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              children: [
                const Icon(
                  Icons.receipt_long_outlined,
                  size: 18,
                  color: Color(0xFF64748B),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Billing is disabled for this Rx — no bill will be saved.',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          RxCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Column(
              children: [
                _buildBillingRow(
                  label: 'Registration fee',
                  controller: _regFeeCtrl,
                ),
                _buildBillingRow(
                  label: 'Consultation fee (${doctor.name})',
                  controller: _consultationFeeCtrl,
                ),
                _buildBillingRow(
                  label: 'Prescribed medications',
                  controller: _medicineFeeCtrl,
                  badge: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'Auto from Rx',
                      style: GoogleFonts.inter(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF034DA2),
                      ),
                    ),
                  ),
                ),
                _buildBillingRow(
                  label: 'Clinical procedure fee',
                  controller: _procedureFeeCtrl,
                ),
                _buildBillingRow(
                  label: 'X-Ray / Scan fee',
                  controller: _xrayFeeCtrl,
                ),
                _buildBillingRow(
                  label: 'Admission charges',
                  controller: _admissionFeeCtrl,
                ),
                _buildBillingRow(
                  label: 'Other services charges',
                  controller: _otherFeeCtrl,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8.0),
                  child: Divider(height: 1, color: Color(0xFFE2E8F0)),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Estimated Total Bill (Queues to Reception)',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF475569),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '₹${_totalBillAmount.toStringAsFixed(0)}',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF034DA2),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildBillingRow({
    required String label,
    required TextEditingController controller,
    Widget? badge,
  }) {
    final isPhone = RxBreakpoints.isPhone(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: isPhone ? 12 : 12.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF334155),
                  ),
                ),
                ?badge,
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: isPhone ? 104 : 130,
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            alignment: Alignment.centerRight,
            child: Row(
              children: [
                Text(
                  '₹',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.right,
                    onChanged: (_) => setState(() {}),
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1E293B),
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCallBellButton(BellCallRx? activeBell) {
    final doctor = ref.read(doctorSessionProvider);
    final isDoctorRinging =
        _isBellDebounced ||
        (activeBell != null &&
            activeBell.isRinging &&
            activeBell.doctorId == doctor.id);
    final isAck =
        activeBell?.status == BellCallStatus.acknowledged &&
        activeBell?.doctorId == doctor.id;

    if (isDoctorRinging) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: RxTokens.softBluePill,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.notifications_active_rounded,
                  size: 15,
                  color: Color(0xFFE11D48),
                ),
                const SizedBox(width: 5),
                Text(
                  'Ringing...',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: RxTokens.primaryBlue,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.stop_circle_rounded, size: 15),
            label: Text(
              'Stop',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            onPressed: _stopCallBell,
          ),
        ],
      );
    }

    String label = isAck ? 'Desk heard' : 'Call Desk';
    Color bgColor = isAck ? const Color(0xFFDCFCE7) : RxTokens.primaryBlue;
    Color fgColor = isAck ? const Color(0xFF15803D) : Colors.white;

    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: bgColor,
        foregroundColor: fgColor,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      icon: Icon(
        isAck
            ? Icons.check_circle_outline_rounded
            : Icons.notifications_active_rounded,
        size: 15,
      ),
      label: Text(
        label,
        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700),
      ),
      onPressed: _ringCallBell,
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0, left: 2),
      child: Text(
        title,
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF1E293B),
        ),
      ),
    );
  }

  Widget _buildInput(String label, TextEditingController ctrl, {String? hint}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11,
            color: const Color(0xFF64748B),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFCBD5E1)),
          ),
          alignment: Alignment.centerLeft,
          child: TextField(
            controller: ctrl,
            onChanged: (_) => setState(() {}),
            style: GoogleFonts.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1E293B),
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
              border: InputBorder.none,
              isDense: true,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDigitDD(String label, int val, ValueChanged<int> onChanged) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11,
              color: const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 4),
          Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFCBD5E1)),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: val,
                isExpanded: true,
                items: List.generate(10, (i) => i).map((i) {
                  return DropdownMenuItem(
                    value: i,
                    child: Text('$i', style: const TextStyle(fontSize: 12)),
                  );
                }).toList(),
                onChanged: (v) {
                  if (v != null) onChanged(v);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFollowUpPresetChip(String label, String number, String unit) {
    final isSelected =
        _customFollowUpDate == null &&
        _followUpNumber == number &&
        _followUpUnit == unit;
    return InkWell(
      onTap: () {
        setState(() {
          _customFollowUpDate = null;
          _followUpNumber = number;
          _followUpQtyCtrl.text = number;
          _followUpUnit = unit;
        });
      },
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF034DA2) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF034DA2)
                : const Color(0xFFCBD5E1),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  // ── Previous Rx Reference Bar & Switcher ──────────────────────────────────
  Widget _buildPreviewHeaderBar(
    VisitRx visit,
    List<PrescriptionRx> patientPrescriptions,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFCBD5E1)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D0F172A),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Live Rx Preview Button
          InkWell(
            onTap: () {
              if (_selectedPreviousRxId != null) {
                setState(() => _selectedPreviousRxId = null);
              }
            },
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: _selectedPreviousRxId == null
                    ? const Color(0xFF034DA2)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.visibility,
                    size: 14,
                    color: _selectedPreviousRxId == null
                        ? Colors.white
                        : const Color(0xFF475569),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Live Rx Preview',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _selectedPreviousRxId == null
                          ? Colors.white
                          : const Color(0xFF475569),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          // Dropdown of previous prescriptions
          Expanded(
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: _selectedPreviousRxId != null
                      ? const Color(0xFF034DA2)
                      : const Color(0xFFCBD5E1),
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String?>(
                  value: _selectedPreviousRxId,
                  isExpanded: true,
                  hint: Text(
                    patientPrescriptions.isEmpty
                        ? 'No Previous Rx'
                        : 'Previous Rx (${patientPrescriptions.length})',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                  icon: const Icon(
                    Icons.arrow_drop_down,
                    color: Color(0xFF034DA2),
                    size: 20,
                  ),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.edit_note,
                            size: 15,
                            color: Color(0xFF034DA2),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '📄 Current Live Draft',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF034DA2),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ...patientPrescriptions.map((prev) {
                      return DropdownMenuItem<String?>(
                        value: prev.id,
                        child: Row(
                          children: [
                            const Icon(
                              Icons.history,
                              size: 14,
                              color: Color(0xFF64748B),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${prev.date} · ${prev.doctorName} (${prev.diagnosis.isNotEmpty ? prev.diagnosis : "Consultation"})',
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  color: const Color(0xFF1E293B),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                  onChanged: (val) {
                    setState(() => _selectedPreviousRxId = val);
                  },
                ),
              ),
            ),
          ),
          if (_selectedPreviousRxId != null) ...[
            const SizedBox(width: 6),
            IconButton(
              icon: const Icon(
                Icons.close_rounded,
                size: 16,
                color: Color(0xFF64748B),
              ),
              tooltip: 'Reset to Live Draft',
              onPressed: () => setState(() => _selectedPreviousRxId = null),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPreviousRxPreview(List<PrescriptionRx> patientPrescriptions) {
    final rx = patientPrescriptions.firstWhere(
      (p) => p.id == _selectedPreviousRxId,
      orElse: () => patientPrescriptions.first,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFBFDBFE)),
          ),
          child: Row(
            children: [
              const Icon(Icons.history_edu, size: 16, color: Color(0xFF034DA2)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Viewing Previous Prescription from ${rx.date} (${rx.doctorName}) for clinical reference',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1E3A8A),
                  ),
                ),
              ),
              InkWell(
                onTap: () => setState(() => _selectedPreviousRxId = null),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF034DA2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'Return to Live Draft',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        PrescriptionLetterheadWidget(rx: rx),
      ],
    );
  }

  void _showMobilePreviewDialog(
    dynamic doctor,
    VisitRx visit,
    List<PrescriptionRx> patientPrescriptions,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Container(
            height: MediaQuery.of(ctx).size.height * 0.9,
            decoration: const BoxDecoration(
              color: Color(0xFFD4DBE4),
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildPreviewHeaderBar(visit, patientPrescriptions),
                const SizedBox(height: 12),
                Expanded(
                  child: SingleChildScrollView(
                    child: _selectedPreviousRxId == null
                        ? _buildLiveLetterheadPreview(doctor, visit)
                        : _buildPreviousRxPreview(patientPrescriptions),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ── Right Side: Live Letterhead Prescription Preview ──────────────────────
  Widget _buildLiveLetterheadPreview(dynamic doctor, VisitRx visit) {
    final isOrtho = doctor.specialtyGroup == 'ortho';

    return Container(
      constraints: const BoxConstraints(
        minHeight: 842, // Standard ISO 216 A4 Height (595 x 842 pt)
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFCBD5E1), width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F0F172A),
            blurRadius: 20,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header (Logo + ILAR Clinic + Doctor Info) ─────────────────────
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Logo
                  Image.asset(
                    'assets/logo/ilar_clinic_logo_png_192x192.png',
                    width: 58,
                    height: 58,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(27),
                      ),
                      child: const Icon(
                        Icons.local_hospital,
                        color: Color(0xFF034DA2),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  // Clinic Brand Title
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ILAR CLINIC',
                          style: GoogleFonts.inter(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: const Color(0xFF034DA2),
                            letterSpacing: 0.5,
                          ),
                        ),
                        Text(
                          'Reg. No. CHEN ALL 2020018492',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                        Text(
                          'A Holistic Women And Ortho Outpatient Care',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFB45309),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Doctor Credentials (Right side)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        doctor.name.toString().toUpperCase(),
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF034DA2),
                        ),
                      ),
                      Text(
                        doctor.qualification,
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          color: const Color(0xFF475569),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        doctor.specialtyTitle,
                        style: GoogleFonts.inter(
                          fontSize: 9.5,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      Text(
                        isOrtho
                            ? 'By Appointment : 99999 99999'
                            : 'By Appointment : 95660 24185',
                        style: GoogleFonts.inter(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // ── Timing Strip ──────────────────────────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 16),
              color: const Color(0xFF034DA2),
              child: Text(
                'Timing : Monday - Saturday | Morning: 10.00 am - 1.00 pm | Evening: 6.30 pm - 8.30 pm',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),

            // ── Patient Banner & Vitals ───────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${visit.patientName} (${visit.ageLabel} / ${visit.gender})',
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        RxFormatters.formatDateFull(DateTime.now()),
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                  Builder(
                    builder: (_) {
                      final vitalsParts = <String>[];
                      if (_bpCtrl.text.trim().isNotEmpty) {
                        vitalsParts.add('BP ${_bpCtrl.text.trim()} mmHg');
                      }
                      if (_pulseCtrl.text.trim().isNotEmpty) {
                        vitalsParts.add('Pulse ${_pulseCtrl.text.trim()} bpm');
                      }
                      if (_spo2Ctrl.text.trim().isNotEmpty) {
                        vitalsParts.add('SpO2 ${_spo2Ctrl.text.trim()}%');
                      }
                      if (_tempCtrl.text.trim().isNotEmpty) {
                        vitalsParts.add('Temp ${_tempCtrl.text.trim()}°F');
                      }
                      if (_rrCtrl.text.trim().isNotEmpty) {
                        vitalsParts.add('RR ${_rrCtrl.text.trim()}/min');
                      }
                      if (_heightCtrl.text.trim().isNotEmpty) {
                        vitalsParts.add('Ht ${_heightCtrl.text.trim()} cm');
                      }
                      if (_weightCtrl.text.trim().isNotEmpty) {
                        vitalsParts.add('Wt ${_weightCtrl.text.trim()} kg');
                      }
                      if (_selectedPedalEdema != 'Absent') {
                        vitalsParts.add('Edema: $_selectedPedalEdema');
                      }

                      if (vitalsParts.isEmpty) {
                        return const SizedBox.shrink();
                      }

                      return Padding(
                        padding: const EdgeInsets.only(top: 8.0, bottom: 12.0),
                        child: Text(
                          vitalsParts.join(' | '),
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            color: const Color(0xFF475569),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      );
                    },
                  ),

                  // ── Examination Block ───────────────────────────────────────
                  Builder(
                    builder: (_) {
                      final hasHistory =
                          _medicalHistoryCtrl.text.trim().isNotEmpty ||
                          _surgicalHistoryCtrl.text.trim().isNotEmpty ||
                          _familyHistoryCtrl.text.trim().isNotEmpty ||
                          _menstrualHistoryCtrl.text.trim().isNotEmpty ||
                          _obstetricHistoryCtrl.text.trim().isNotEmpty;

                      final hasExamDetails =
                          _chiefComplaintsCtrl.text.trim().isNotEmpty ||
                          (isOrtho &&
                              (_romCtrl.text.trim().isNotEmpty ||
                                  _jointSwelling ||
                                  _jointTenderness)) ||
                          (!isOrtho &&
                              (_gestationalAge != null || _lmpDate != null)) ||
                          _clinicalFindingsCtrl.text.trim().isNotEmpty ||
                          hasHistory;

                      if (!hasExamDetails) return const SizedBox.shrink();

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Examination',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF034DA2),
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (_chiefComplaintsCtrl.text.trim().isNotEmpty) ...[
                            Text(
                              'Complaints: ${_chiefComplaintsCtrl.text.trim()}',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1E293B),
                              ),
                            ),
                            const SizedBox(height: 2),
                          ],
                          if (isOrtho &&
                              (_romCtrl.text.trim().isNotEmpty ||
                                  _jointSwelling ||
                                  _jointTenderness)) ...[
                            Text(
                              'Joint: $_selectedJoint${_romCtrl.text.trim().isNotEmpty ? " · ROM: ${_romCtrl.text.trim()}" : ""}${_jointTenderness ? " · Tenderness: Present" : ""}${_jointSwelling ? " · Swelling: Present" : ""}',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: const Color(0xFF1E293B),
                              ),
                            ),
                            const SizedBox(height: 2),
                          ],
                          if (!isOrtho &&
                              (_gestationalAge != null ||
                                  _lmpDate != null)) ...[
                            Text(
                              [
                                'Obstetrics:',
                                if (_lmpDate != null)
                                  'LMP ${RxFormatters.formatDateFull(_lmpDate!)}',
                                if (_eddDate != null)
                                  'EDD ${RxFormatters.formatDateFull(_eddDate!)}',
                                if (_gestationalAge != null &&
                                    _gestationalAge!.isNotEmpty)
                                  'GA $_gestationalAge',
                                'G$_gravida P$_para L$_living A$_abortions',
                              ].join(' · '),
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: const Color(0xFF1E293B),
                              ),
                            ),
                            const SizedBox(height: 2),
                          ],
                          if (_clinicalFindingsCtrl.text.trim().isNotEmpty) ...[
                            Text(
                              'Examination: ${_clinicalFindingsCtrl.text.trim()}',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: const Color(0xFF1E293B),
                              ),
                            ),
                            const SizedBox(height: 2),
                          ],
                          if (_medicalHistoryCtrl.text.trim().isNotEmpty) ...[
                            Text(
                              'Medical History: ${_medicalHistoryCtrl.text.trim()}',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: const Color(0xFF475569),
                              ),
                            ),
                            const SizedBox(height: 2),
                          ],
                          if (_surgicalHistoryCtrl.text.trim().isNotEmpty) ...[
                            Text(
                              'Surgical History: ${_surgicalHistoryCtrl.text.trim()}',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: const Color(0xFF475569),
                              ),
                            ),
                            const SizedBox(height: 2),
                          ],
                          if (_familyHistoryCtrl.text.trim().isNotEmpty) ...[
                            Text(
                              'Family History: ${_familyHistoryCtrl.text.trim()}',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: const Color(0xFF475569),
                              ),
                            ),
                            const SizedBox(height: 2),
                          ],
                          if (_menstrualHistoryCtrl.text.trim().isNotEmpty) ...[
                            Text(
                              'Menstrual History: ${_menstrualHistoryCtrl.text.trim()}',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: const Color(0xFF475569),
                              ),
                            ),
                            const SizedBox(height: 2),
                          ],
                          if (_obstetricHistoryCtrl.text.trim().isNotEmpty) ...[
                            Text(
                              'Obstetric History: ${_obstetricHistoryCtrl.text.trim()}',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: const Color(0xFF475569),
                              ),
                            ),
                            const SizedBox(height: 2),
                          ],
                          const SizedBox(height: 14),
                        ],
                      );
                    },
                  ),

                  // ── Rx Medications ──────────────────────────────────────────
                  if (_prescribedMeds.isNotEmpty) ...[
                    Text(
                      '℞ Medications',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF034DA2),
                      ),
                    ),
                    const SizedBox(height: 6),

                    // Table
                    Table(
                      columnWidths: const {
                        0: FlexColumnWidth(4.5),
                        1: FlexColumnWidth(1.8),
                        2: FlexColumnWidth(2.5),
                        3: FlexColumnWidth(1.2),
                      },
                      children: [
                        TableRow(
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                          ),
                          children: [
                            _buildTableHeader('Medicine'),
                            _buildTableHeader('Dose'),
                            _buildTableHeader('Timing'),
                            _buildTableHeader('Days'),
                          ],
                        ),
                        ..._prescribedMeds.map((m) {
                          return TableRow(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6.0,
                                ),
                                child: Text(
                                  m.brandName,
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF1E293B),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6.0,
                                ),
                                child: Text(
                                  m.frequency,
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: const Color(0xFF475569),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6.0,
                                ),
                                child: Text(
                                  m.timing,
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: const Color(0xFF475569),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6.0,
                                ),
                                child: Text(
                                  m.duration.replaceAll(RegExp(r'[^0-9]'), ''),
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: const Color(0xFF475569),
                                  ),
                                ),
                              ),
                            ],
                          );
                        }),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Surgical / Procedure Advised
                  if (_surgeryRecommended &&
                      _customProcedureCtrl.text.trim().isNotEmpty) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFFECACA)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.medical_services_outlined,
                                size: 14,
                                color: Color(0xFFDC2626),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Procedure Advised:',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFFDC2626),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _customProcedureCtrl.text.trim(),
                                  style: GoogleFonts.inter(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF991B1B),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Type: ${_selectedProcedureTypes.isNotEmpty ? _selectedProcedureTypes.join(", ") : "Elective"} · ${_assignSurgeryToReceptionist ? "Date: To be scheduled by Receptionist" : (_exactSurgeryDate != null ? "Date: ${RxFormatters.formatDateShort(_exactSurgeryDate!)}" : "Date: Tentative")} · Location: $_surgeryLocation',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF7F1D1D),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Investigations Advised
                  if (_investigationsCtrl.text.trim().isNotEmpty) ...[
                    Text(
                      'Investigations Advised',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF034DA2),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _investigationsCtrl.text.trim(),
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1E293B),
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Advice
                  if (_adviceCtrl.text.trim().isNotEmpty) ...[
                    Text(
                      'Advice: ${_adviceCtrl.text.trim()}',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],

                  // Follow-up Pill
                  if (_hasFollowUp) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'Next follow-up: $_followUpFormattedLabel',
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF034DA2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),

            // ── Flexible Space to always maintain standard A4 proportions ─────
            const Spacer(),
            const SizedBox(height: 24),

            // ── Doctor Signature Line ──────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerRight,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      doctor.name,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      doctor.qualification,
                      style: GoogleFonts.inter(
                        fontSize: 9.5,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // ── Bottom Address Bar (Always pinned to bottom of A4) ────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
              color: const Color(0xFF034DA2),
              child: Text(
                'Perambur Barracks Road • Perambur BB Road • Kavaralpettai',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 9,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTableHeader(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 10.5,
          color: const Color(0xFF64748B),
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
