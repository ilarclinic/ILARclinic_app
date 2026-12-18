import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../shared/widgets/center_loading_overlay.dart';
import '../../../core/models/visit_vitals.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../data/models/clinic_config_rx.dart';
import '../../data/models/patient_rx.dart';
import '../../data/models/visit_rx.dart';
import '../../providers/receptionist_providers.dart';
import '../breakpoints.dart';
import 'new_patient_controller.dart';

class NewPatientScreen extends ConsumerStatefulWidget {
  const NewPatientScreen({super.key});

  @override
  ConsumerState<NewPatientScreen> createState() => _NewPatientScreenState();
}

class _NewPatientScreenState extends ConsumerState<NewPatientScreen> {
  final _phoneCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();
  final _guardianNameCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  final _spo2Ctrl = TextEditingController();
  final _pulseCtrl = TextEditingController();
  final _bpCtrl = TextEditingController();
  final _tempCtrl = TextEditingController();
  final _rrCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _phoneFocus = FocusNode();

  final List<String> _guardianRelations = [
    'Mother',
    'Father',
    'Spouse',
    'Son or daughter',
    'Sibling',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _phoneFocus.requestFocus();
      final config = ref.read(clinicConfigStreamProvider).value;
      if (config != null && config.doctors.isNotEmpty) {
        final ctrl = ref.read(newPatientControllerProvider.notifier);
        if (ref.read(newPatientControllerProvider).selectedDoctorId == null) {
          ctrl.setDoctor(config.doctors.first.id);
        }
      }
    });
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    _guardianNameCtrl.dispose();
    _reasonCtrl.dispose();
    _spo2Ctrl.dispose();
    _pulseCtrl.dispose();
    _bpCtrl.dispose();
    _tempCtrl.dispose();
    _rrCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  void _syncControllersWithState(NewPatientState state) {
    if (_phoneCtrl.text != state.phone) {
      _phoneCtrl.text = state.phone;
    }
    if (_nameCtrl.text != state.name) {
      _nameCtrl.text = state.name;
    }
    final ageStr = state.ageValue != null ? state.ageValue.toString() : '';
    if (_ageCtrl.text != ageStr) {
      _ageCtrl.text = ageStr;
    }
    if (_guardianNameCtrl.text != (state.guardianName ?? '')) {
      _guardianNameCtrl.text = state.guardianName ?? '';
    }
    if (_reasonCtrl.text != (state.reason ?? '')) {
      _reasonCtrl.text = state.reason ?? '';
    }
    if (_spo2Ctrl.text != state.spo2) _spo2Ctrl.text = state.spo2;
    if (_pulseCtrl.text != state.pulse) _pulseCtrl.text = state.pulse;
    if (_bpCtrl.text != state.bp) _bpCtrl.text = state.bp;
    if (_tempCtrl.text != state.temperature) _tempCtrl.text = state.temperature;
    if (_rrCtrl.text != state.rr) _rrCtrl.text = state.rr;
    if (_heightCtrl.text != state.height) _heightCtrl.text = state.height;
    if (_weightCtrl.text != state.weight) _weightCtrl.text = state.weight;
  }

  Future<void> _handleFormSubmit(ClinicConfig config) async {
    final ctrl = ref.read(newPatientControllerProvider.notifier);
    final token = await CenterLoadingOverlay.run(
      context,
      () => ctrl.submitAddPatient(config),
      message: 'Registering patient...',
    );

    if (!mounted || token == null) return;

    _showSuccessDialog(token);
  }

  void _showSuccessDialog(int token) {
    final state = ref.read(newPatientControllerProvider);
    final config =
        ref.read(clinicConfigStreamProvider).value ?? const ClinicConfig();
    final doc = config.doctors.firstWhere(
      (d) => d.id == state.selectedDoctorId,
      orElse: () => config.doctors.first,
    );

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Color(0xFFDCFCE7),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: Color(0xFF16A34A),
                size: 48,
              ),
            ),
            const SizedBox(height: 16),
            Text('Patient Registered!', style: AppTextStyles.titleMedium),
            const SizedBox(height: 8),
            Text(
              '${state.name} has been added to ${doc.name}\'s queue.',
              textAlign: TextAlign.center,
              style: AppTextStyles.muted,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    'TOKEN NUMBER',
                    style: AppTextStyles.caption.copyWith(letterSpacing: 1.2),
                  ),
                  Text(
                    '#$token',
                    style: GoogleFonts.firaCode(
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      ref
                          .read(newPatientControllerProvider.notifier)
                          .resetForm(keepDoctor: true);
                      _phoneFocus.requestFocus();
                    },
                    child: const Text('Add Another'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      ref
                          .read(newPatientControllerProvider.notifier)
                          .resetForm(keepDoctor: true);
                      context.go('/receptionist/queue');
                    },
                    child: const Text(
                      'View Queue',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(newPatientControllerProvider);
    final config =
        ref.watch(clinicConfigStreamProvider).value ?? const ClinicConfig();
    final allVisits = ref.watch(visitsStreamProvider).value ?? [];
    final todayYMD = DateTime.now().toIso8601String().split('T')[0];

    _syncControllersWithState(state);

    final isValid = state.isValid(config);
    final isDesktop = !RxBreakpoints.isPhone(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FA),
      body: Column(
        children: [
          // ── Scrollable Form Area ──────────────────────────────────────────
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 36 : 16,
                vertical: isDesktop ? 28 : 20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Page Title
                  Text(
                    'New patient',
                    style: GoogleFonts.inter(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Add a walk-in patient to today\'s queue',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: const Color(0xFF64748B),
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 2-Column Desktop or 1-Column Mobile Layout
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 860;

                      final leftColumn = Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildPatientCard(state),
                          const SizedBox(height: 20),
                          _buildVitalsCard(state),
                        ],
                      );
                      final rightDoctorCard = _buildDoctorAndReasonCard(
                        state,
                        config,
                        allVisits,
                        todayYMD,
                      );

                      if (isWide) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 5, child: leftColumn),
                            const SizedBox(width: 24),
                            Expanded(flex: 4, child: rightDoctorCard),
                          ],
                        );
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          leftColumn,
                          const SizedBox(height: 20),
                          rightDoctorCard,
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          // ── Bottom Sticky Action Bar ──────────────────────────────────────
          _buildBottomBar(state, config, isValid),
        ],
      ),
    );
  }

  // ── Left Card: Patient ────────────────────────────────────────────────────
  Widget _buildPatientCard(NewPatientState state) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Patient',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 20),

          // Mobile Number
          Text(
            'Mobile number',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: const Color(0xFF475569),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Text(
                    '+91',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _phoneCtrl,
                    focusNode: _phoneFocus,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ],
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: const Color(0xFF0F172A),
                    ),
                    decoration: InputDecoration(
                      hintText: '10-digit mobile number',
                      hintStyle: GoogleFonts.inter(
                        color: const Color(0xFF94A3B8),
                        fontSize: 14,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      suffixIcon: state.lookupStatus == LookupStatus.loading
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : null,
                    ),
                    onChanged: (val) {
                      ref
                          .read(newPatientControllerProvider.notifier)
                          .setPhone(val);
                    },
                  ),
                ),
              ],
            ),
          ),

          // Lookup Status Banner (if returning / booked)
          if (state.lookupStatus == LookupStatus.returningPatient) ...[
            const SizedBox(height: 12),
            _StatusBanner(
              color: const Color(0xFFEFF6FF),
              borderColor: const Color(0xFFBFDBFE),
              icon: Icons.history_rounded,
              iconColor: AppColors.primary,
              title: 'Returning Patient Found',
              subtitle: 'Details populated from records.',
              action: state.isFieldsLocked
                  ? TextButton(
                      onPressed: () {
                        ref
                            .read(newPatientControllerProvider.notifier)
                            .unlockFields();
                      },
                      child: const Text('Edit details'),
                    )
                  : null,
            ),
          ] else if (state.lookupStatus == LookupStatus.onlineBookingToday) ...[
            const SizedBox(height: 12),
            _StatusBanner(
              color: const Color(0xFFFEF3C7),
              borderColor: const Color(0xFFFDE68A),
              icon: Icons.calendar_month_rounded,
              iconColor: const Color(0xFFD97706),
              title: 'Online Booking Found Today',
              subtitle:
                  'Booked online with Dr. ${state.existingVisit?.doctorName}',
              action: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: state.isSaving
                    ? null
                    : () async {
                        final ok = await ref
                            .read(newPatientControllerProvider.notifier)
                            .checkInOnlineBooking();
                        if (ok && mounted) {
                          _showSuccessDialog(state.existingVisit!.tokenNo);
                        }
                      },
                child: const Text(
                  'Check In',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
          ] else if (state.lookupStatus ==
              LookupStatus.alreadyInQueueSameDoctor) ...[
            const SizedBox(height: 12),
            _StatusBanner(
              color: const Color(0xFFFEE2E2),
              borderColor: const Color(0xFFFECACA),
              icon: Icons.block_rounded,
              iconColor: AppColors.error,
              title:
                  'Already in Queue (Token #${state.existingVisit?.tokenNo})',
              subtitle:
                  'Patient is waiting for Dr. ${state.existingVisit?.doctorName}.',
              action: TextButton(
                onPressed: () => context.go('/receptionist/queue'),
                child: const Text('Open in queue'),
              ),
            ),
          ] else if (state.lookupStatus == LookupStatus.inQueueOtherDoctor) ...[
            const SizedBox(height: 12),
            _StatusBanner(
              color: const Color(0xFFFEF9C3),
              borderColor: const Color(0xFFFEF08A),
              icon: Icons.info_outline_rounded,
              iconColor: const Color(0xFFCA8A04),
              title:
                  'Already in Queue with Dr. ${state.existingVisit?.doctorName}',
              subtitle: 'You can still add for another doctor if needed.',
            ),
          ],
          const SizedBox(height: 18),

          // Full Name
          Text(
            'Full name',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: const Color(0xFF475569),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: TextField(
              controller: _nameCtrl,
              enabled: !state.isFieldsLocked,
              textCapitalization: TextCapitalization.words,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: const Color(0xFF0F172A),
              ),
              decoration: InputDecoration(
                hintText: 'Patient\'s full name',
                hintStyle: GoogleFonts.inter(
                  color: const Color(0xFF94A3B8),
                  fontSize: 14,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
              ),
              onChanged: (val) {
                ref.read(newPatientControllerProvider.notifier).setName(val);
              },
            ),
          ),
          const SizedBox(height: 18),

          // Age
          Text(
            'Age',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: const Color(0xFF475569),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: TextField(
                    controller: _ageCtrl,
                    enabled: !state.isFieldsLocked,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: const Color(0xFF0F172A),
                    ),
                    decoration: InputDecoration(
                      hintText: 'e.g. 32',
                      hintStyle: GoogleFonts.inter(
                        color: const Color(0xFF94A3B8),
                        fontSize: 14,
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                    onChanged: (val) {
                      final parsed = int.tryParse(val);
                      ref
                          .read(newPatientControllerProvider.notifier)
                          .setAge(parsed);
                    },
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // Years / Months Toggle
              Expanded(
                flex: 3,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _UnitToggleItem(
                          label: 'Years',
                          isSelected: state.ageUnit == AgeUnit.years,
                          onTap: state.isFieldsLocked
                              ? null
                              : () => ref
                                    .read(newPatientControllerProvider.notifier)
                                    .setAgeUnit(AgeUnit.years),
                        ),
                      ),
                      Expanded(
                        child: _UnitToggleItem(
                          label: 'Months',
                          isSelected: state.ageUnit == AgeUnit.months,
                          onTap: state.isFieldsLocked
                              ? null
                              : () => ref
                                    .read(newPatientControllerProvider.notifier)
                                    .setAgeUnit(AgeUnit.months),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Guardian Details if under 18
          if (state.isUnder18) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Guardian Information (Under 18)',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: const Color(0xFF034DA2),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: TextField(
                            controller: _guardianNameCtrl,
                            enabled: !state.isFieldsLocked,
                            textCapitalization: TextCapitalization.words,
                            style: GoogleFonts.inter(fontSize: 13),
                            decoration: const InputDecoration(
                              hintText: 'Guardian Name *',
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              isDense: true,
                            ),
                            onChanged: (val) {
                              ref
                                  .read(newPatientControllerProvider.notifier)
                                  .setGuardianName(val);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: state.guardianRelation,
                              hint: const Text(
                                'Relation *',
                                style: TextStyle(fontSize: 13),
                              ),
                              isExpanded: true,
                              items: _guardianRelations.map((r) {
                                return DropdownMenuItem(
                                  value: r,
                                  child: Text(
                                    r,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                );
                              }).toList(),
                              onChanged: state.isFieldsLocked
                                  ? null
                                  : (val) {
                                      ref
                                          .read(
                                            newPatientControllerProvider
                                                .notifier,
                                          )
                                          .setGuardianRelation(val);
                                    },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),

          // Gender
          Text(
            'Gender',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: const Color(0xFF475569),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _GenderSegmentItem(
                    label: 'Male',
                    isSelected: state.gender == Gender.male,
                    onTap: state.isFieldsLocked
                        ? null
                        : () => ref
                              .read(newPatientControllerProvider.notifier)
                              .setGender(Gender.male),
                  ),
                ),
                Expanded(
                  child: _GenderSegmentItem(
                    label: 'Female',
                    isSelected: state.gender == Gender.female,
                    onTap: state.isFieldsLocked
                        ? null
                        : () => ref
                              .read(newPatientControllerProvider.notifier)
                              .setGender(Gender.female),
                  ),
                ),
                Expanded(
                  child: _GenderSegmentItem(
                    label: 'Other',
                    isSelected: state.gender == Gender.other,
                    onTap: state.isFieldsLocked
                        ? null
                        : () => ref
                              .read(newPatientControllerProvider.notifier)
                              .setGender(Gender.other),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Left Card (Bottom): Vitals (Optional, Shared with Doctor Rx) ──────────
  Widget _buildVitalsCard(NewPatientState state) {
    final ctrl = ref.read(newPatientControllerProvider.notifier);

    final fields = <Widget>[
      _buildVitalInput(
        fieldKey: const Key('rec_vital_spo2'),
        label: 'SpO2 (%)',
        hint: '98',
        controller: _spo2Ctrl,
        onChanged: ctrl.setSpo2,
      ),
      _buildVitalInput(
        fieldKey: const Key('rec_vital_pulse'),
        label: 'Pulse (bpm)',
        hint: '76',
        controller: _pulseCtrl,
        onChanged: ctrl.setPulse,
      ),
      _buildVitalInput(
        fieldKey: const Key('rec_vital_bp'),
        label: 'BP (mmHg)',
        hint: '120/80',
        controller: _bpCtrl,
        onChanged: ctrl.setBp,
      ),
      _buildVitalInput(
        fieldKey: const Key('rec_vital_temp'),
        label: 'Temp (°F)',
        hint: '98.6',
        controller: _tempCtrl,
        onChanged: ctrl.setTemperature,
      ),
      _buildVitalInput(
        fieldKey: const Key('rec_vital_rr'),
        label: 'RR (/min)',
        hint: '16',
        controller: _rrCtrl,
        onChanged: ctrl.setRr,
      ),
      _buildVitalInput(
        fieldKey: const Key('rec_vital_height'),
        label: 'Height (cm)',
        hint: '—',
        controller: _heightCtrl,
        onChanged: ctrl.setHeight,
      ),
      _buildVitalInput(
        fieldKey: const Key('rec_vital_weight'),
        label: 'Weight (kg)',
        hint: '—',
        controller: _weightCtrl,
        onChanged: ctrl.setWeight,
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pedal edema',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: const Color(0xFF475569),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                key: const Key('rec_vital_pedal_edema'),
                value: kPedalEdemaPresets.contains(state.pedalEdema)
                    ? state.pedalEdema
                    : kPedalEdemaPresets.first,
                isExpanded: true,
                items: kPedalEdemaPresets.map((e) {
                  return DropdownMenuItem(
                    value: e,
                    child: Text(
                      e,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) ctrl.setPedalEdema(val);
                },
              ),
            ),
          ),
        ],
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Vitals',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Optional · Syncs to Doctor Rx',
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 420 ? 4 : 2;
              final rows = <Widget>[];
              for (int i = 0; i < fields.length; i += cols) {
                final slice = fields.skip(i).take(cols).toList();
                rows.add(
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (int j = 0; j < cols; j++) ...[
                        if (j > 0) const SizedBox(width: 10),
                        Expanded(
                          child: j < slice.length
                              ? slice[j]
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                );
                if (i + cols < fields.length) {
                  rows.add(const SizedBox(height: 12));
                }
              }
              return Column(children: rows);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildVitalInput({
    required Key fieldKey,
    required String label,
    required String hint,
    required TextEditingController controller,
    required ValueChanged<String> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: const Color(0xFF475569),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.centerLeft,
          child: TextField(
            key: fieldKey,
            controller: controller,
            onChanged: onChanged,
            style: GoogleFonts.inter(
              fontSize: 13.5,
              color: const Color(0xFF0F172A),
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: GoogleFonts.inter(
                color: const Color(0xFF94A3B8),
                fontSize: 13,
              ),
              border: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ),
      ],
    );
  }

  // ── Right Card: Doctor & Reason for Visit ─────────────────────────────────
  Widget _buildDoctorAndReasonCard(
    NewPatientState state,
    ClinicConfig config,
    List<VisitRx> allVisits,
    String todayYMD,
  ) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Doctor',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 14),

          // Doctor List
          Column(
            children: config.doctors.map((doc) {
              final waitingCount = allVisits
                  .where(
                    (v) =>
                        v.doctorId == doc.id &&
                        v.date == todayYMD &&
                        (v.status == VisitStatus.waiting ||
                            v.status == VisitStatus.booked),
                  )
                  .length;

              final isSelected = state.selectedDoctorId == doc.id;

              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  onTap: () {
                    ref
                        .read(newPatientControllerProvider.notifier)
                        .setDoctor(doc.id);
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFEBF3FC)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: isSelected
                              ? const Color(0xFF034DA2)
                              : const Color(0xFFE8F1FC),
                          child: Text(
                            doc.name.contains('Anuradha')
                                ? 'LA'
                                : (doc.name.contains('Ramprasath')
                                      ? 'DR'
                                      : (doc.name.isNotEmpty
                                            ? doc.name[0]
                                            : 'D')),
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                              color: isSelected
                                  ? Colors.white
                                  : const Color(0xFF034DA2),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                doc.name,
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF0F172A),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                doc.specialtySubtitle,
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: const Color(0xFF64748B),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          waitingCount == 0 ? 'No wait' : '$waitingCount wait',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: isSelected
                                ? const Color(0xFF034DA2)
                                : const Color(0xFF64748B),
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                        if (isSelected) ...[
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.check_rounded,
                            color: Color(0xFF034DA2),
                            size: 18,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 22),

          // Reason for visit (optional)
          Text(
            'Reason for visit (optional)',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: const Color(0xFF64748B),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                TextField(
                  controller: _reasonCtrl,
                  maxLength: 200,
                  maxLines: 3,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: const Color(0xFF0F172A),
                  ),
                  decoration: InputDecoration(
                    hintText: 'Symptoms or reason for visit',
                    hintStyle: GoogleFonts.inter(
                      color: const Color(0xFF94A3B8),
                      fontSize: 13,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    counterText: '',
                  ),
                  onChanged: (val) {
                    ref
                        .read(newPatientControllerProvider.notifier)
                        .setReason(val);
                  },
                ),
                Text(
                  '${_reasonCtrl.text.length}/200',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Preset Reason Chips
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ['Fever', 'Follow-up', 'Pain', 'Check-up'].map((chip) {
              final isSel = state.reason == chip;
              return InkWell(
                onTap: () {
                  final next = isSel ? '' : chip;
                  ref
                      .read(newPatientControllerProvider.notifier)
                      .setReason(next);
                },
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: isSel
                        ? const Color(0xFFE8F1FC)
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSel
                          ? const Color(0xFF034DA2)
                          : Colors.transparent,
                    ),
                  ),
                  child: Text(
                    chip,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                      color: isSel
                          ? const Color(0xFF034DA2)
                          : const Color(0xFF475569),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ── Bottom Action Bar ─────────────────────────────────────────────────────
  Widget _buildBottomBar(
    NewPatientState state,
    ClinicConfig config,
    bool isValid,
  ) {
    final now = DateTime.now();
    final hour = now.hour > 12
        ? now.hour - 12
        : (now.hour == 0 ? 12 : now.hour);
    final minute = now.minute.toString().padLeft(2, '0');
    final period = now.hour >= 12 ? 'PM' : 'AM';
    final timeStr = '$hour:$minute $period';

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 740;

        final consentWidget = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Checkbox(
              value: state.deskConsent,
              activeColor: const Color(0xFF034DA2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
              onChanged: (val) {
                ref
                    .read(newPatientControllerProvider.notifier)
                    .setDeskConsent(val ?? false);
              },
            ),
            Flexible(
              child: Text(
                'Patient agrees to the clinic storing their details',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: const Color(0xFF334155),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        );

        final actionButtons = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () =>
                  ref.read(newPatientControllerProvider.notifier).resetForm(),
              child: Text(
                'Clear',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: const Color(0xFF475569),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF034DA2),
                disabledBackgroundColor: const Color(0xFF94A3B8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                elevation: 0,
              ),
              onPressed: isValid && !state.isSaving
                  ? () => _handleFormSubmit(config)
                  : null,
              child: state.isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : Text(
                      'Add patient',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
            ),
          ],
        );

        if (isNarrow) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      'Check-in ',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                    Text(
                      timeStr,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: consentWidget),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [actionButtons],
                ),
              ],
            ),
          );
        }

        // Desktop layout matching the image exactly
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
          ),
          child: Row(
            children: [
              Text(
                'Check-in ',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: const Color(0xFF64748B),
                ),
              ),
              Text(
                timeStr,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(width: 24),
              Expanded(child: consentWidget),
              const SizedBox(width: 16),
              actionButtons,
            ],
          ),
        );
      },
    );
  }
}

// ── Supporting Widgets ──────────────────────────────────────────────────────

class _UnitToggleItem extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback? onTap;

  const _UnitToggleItem({
    required this.label,
    required this.isSelected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF034DA2) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? Colors.white : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }
}

class _GenderSegmentItem extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback? onTap;

  const _GenderSegmentItem({
    required this.label,
    required this.isSelected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected
                ? const Color(0xFF0F172A)
                : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final Color color;
  final Color borderColor;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Widget? action;

  const _StatusBanner({
    required this.color,
    required this.borderColor,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                Text(
                  subtitle,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}
