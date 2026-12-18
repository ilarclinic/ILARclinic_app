import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../receptionist/data/models/bill_rx.dart';
import '../../../receptionist/data/models/patient_rx.dart';
import '../../../receptionist/data/models/visit_rx.dart';
import '../../../receptionist/providers/billing_service.dart';
import '../../../receptionist/providers/receptionist_providers.dart';
import '../../../receptionist/ui/breakpoints.dart';
import '../../../receptionist/ui/shared/rx_formatters.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';
import '../../data/models/medicine_rx.dart';
import '../../providers/doctor_providers.dart';
import '../../providers/doctor_session_provider.dart';
import '../billing/doctor_bill_creator_sheet.dart';
import 'add_patient_sheet.dart';

class DoctorPatientsScreen extends ConsumerStatefulWidget {
  const DoctorPatientsScreen({super.key});

  @override
  ConsumerState<DoctorPatientsScreen> createState() =>
      _DoctorPatientsScreenState();
}

class _DoctorPatientsScreenState extends ConsumerState<DoctorPatientsScreen> {
  final _searchCtrl = TextEditingController();

  String _genderFilter = 'All'; // 'All', 'Male', 'Female', 'Other'
  String _ageFilter = 'All'; // 'All', 'Child', 'Teen', 'Adult', 'Senior'
  String _sourceFilter = 'All'; // 'All', 'Online', 'Walk-in'
  String _seenByFilter = 'All'; // 'All', 'Me'
  String _sortBy = 'Recent visit'; // 'Recent visit', 'Name A to Z'

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _clearFilters() {
    setState(() {
      _searchCtrl.clear();
      _genderFilter = 'All';
      _ageFilter = 'All';
      _sourceFilter = 'All';
      _seenByFilter = 'All';
      _sortBy = 'Recent visit';
    });
  }

  Future<void> _openAddPatientSheet() async {
    final result = await AddPatientSheet.show(context);
    if (result == null || !mounted) return;

    final patient = result.patient;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('✓ ${patient.name} registered successfully!'),
        backgroundColor: const Color(0xFF16A34A),
      ),
    );

    // Prompt doctor to start consultation if desired
    final startConsultation = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Start Consultation Now?',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: RxTokens.textDark,
          ),
        ),
        content: Text(
          '${patient.name} has been added. Would you like to start a consultation right away?',
          style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Later',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: RxTokens.textMuted,
              ),
            ),
          ),
          RxPrimaryButton(
            label: 'Start Now',
            icon: Icons.play_arrow_rounded,
            height: 40,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    if (startConsultation == true && mounted) {
      await _handleNewRx(patient);
    }
  }

  Future<void> _handleNewRx(PatientRx patient) async {
    final doctor = ref.read(doctorSessionProvider);
    final allVisits = ref.read(visitsStreamProvider).value ?? [];
    final todayYMD = DateTime.now().toIso8601String().split('T')[0];

    // Find if patient has an active visit with this doctor today
    final todayVisit = allVisits.where((v) {
      final docMatches =
          v.doctorId == doctor.id ||
          v.doctorName.toLowerCase().contains(doctor.id);
      final isPending =
          v.status == VisitStatus.waiting ||
          v.status == VisitStatus.inConsultation ||
          v.status == VisitStatus.booked;
      return v.patientId == patient.id &&
          docMatches &&
          v.date == todayYMD &&
          isPending;
    }).firstOrNull;

    if (todayVisit != null) {
      context.push('/doctor/consultation/${todayVisit.id}');
      return;
    }

    // No visit today -> ask doctor to create walk-in visit
    final createVisit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Start Consultation?',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: RxTokens.textDark,
          ),
        ),
        content: Text(
          '${patient.name} has no scheduled appointment today. Start a new walk-in consultation now?',
          style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: RxTokens.textMuted,
              ),
            ),
          ),
          RxPrimaryButton(
            label: 'Start Visit Now',
            height: 40,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    if (createVisit == true && mounted) {
      final nextToken = allVisits.where((v) => v.date == todayYMD).length + 1;
      final newVisit = VisitRx(
        id: 'VISIT-${DateTime.now().millisecondsSinceEpoch}',
        patientId: patient.id,
        patientName: patient.name,
        phone: patient.phone,
        ageLabel: patient.ageLabel,
        gender: patient.gender.name,
        doctorId: doctor.id,
        doctorName: doctor.name,
        date: todayYMD,
        source: VisitSource.walkin,
        tokenNo: nextToken,
        status: VisitStatus.inConsultation,
        checkInAt: DateTime.now(),
        createdBy: doctor.name,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await ref.read(visitsRepositoryProvider).createVisit(newVisit);
      if (mounted) {
        context.push('/doctor/consultation/${newVisit.id}');
      }
    }
  }

  void _openDoctorBillingDialog(PatientRx patient) {
    DoctorBillCreatorSheet.show(context, patient);
  }

  @override
  Widget build(BuildContext context) {
    final allPatients = ref.watch(patientsStreamProvider).value ?? [];
    final allVisits = ref.watch(visitsStreamProvider).value ?? [];
    final doctor = ref.watch(doctorSessionProvider);
    final isDesktop = RxBreakpoints.isDesktop(context);
    final isPhone = RxBreakpoints.isPhone(context);

    // Apply Filters
    final filteredPatients = allPatients.where((p) {
      // 1. Search (name or phone)
      final query = _searchCtrl.text.trim().toLowerCase();
      if (query.isNotEmpty) {
        final matchesName = p.name.toLowerCase().contains(query);
        final matchesPhone = p.phone.contains(query);
        if (!matchesName && !matchesPhone) return false;
      }

      // 2. Gender
      if (_genderFilter != 'All' &&
          p.gender.name.toLowerCase() != _genderFilter.toLowerCase()) {
        return false;
      }

      // 3. Age
      if (_ageFilter != 'All') {
        final age = p.ageValue;
        if (_ageFilter == 'Child' && age >= 12) return false;
        if (_ageFilter == 'Teen' && (age < 12 || age > 17)) return false;
        if (_ageFilter == 'Adult' && (age < 18 || age > 59)) return false;
        if (_ageFilter == 'Senior' && age < 60) return false;
      }

      // 4. Source
      if (_sourceFilter == 'Online' && p.source != PatientSource.app) {
        return false;
      }
      if (_sourceFilter == 'Walk-in' && p.source != PatientSource.reception) {
        return false;
      }

      // 5. Seen By
      if (_seenByFilter == 'Me') {
        final hasSeen = allVisits.any(
          (v) =>
              v.patientId == p.id &&
              (v.doctorId == doctor.id ||
                  v.doctorName.toLowerCase().contains(doctor.id)),
        );
        if (!hasSeen) return false;
      }

      return true;
    }).toList();

    // Sorting
    if (_sortBy == 'Name A to Z') {
      filteredPatients.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    } else {
      filteredPatients.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }

    return Container(
      color: RxTokens.canvasBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header & Filter Toolbar ───────────────────────────────────────
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop ? 36 : 16,
              vertical: isDesktop ? 22 : 16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RxPageHeader(
                  title: 'Patients',
                  subtitle:
                      'Master patient directory (${filteredPatients.length} found)',
                  trailing: isPhone
                      ? IconButton(
                          style: IconButton.styleFrom(
                            backgroundColor: RxTokens.primaryBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.all(10),
                          ),
                          icon: const Icon(
                            Icons.person_add_alt_1_rounded,
                            size: 20,
                          ),
                          tooltip: 'Add Patient',
                          onPressed: _openAddPatientSheet,
                        )
                      : RxPrimaryButton(
                          label: 'Add Patient',
                          icon: Icons.person_add_alt_1_rounded,
                          height: 42,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          onPressed: _openAddPatientSheet,
                        ),
                ),
                const SizedBox(height: 16),

                // Search Bar
                RxInputContainer(
                  child: Row(
                    children: [
                      const Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: RxTokens.textHint,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            color: RxTokens.textDark,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Search patient by name or phone...',
                            hintStyle: GoogleFonts.inter(
                              fontSize: 14,
                              color: RxTokens.textHint,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 12,
                            ),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      if (_searchCtrl.text.isNotEmpty)
                        IconButton(
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: RxTokens.textMuted,
                          ),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Multi-Filter Wrapping Row
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildDropdownFilter(
                        'Gender',
                        _genderFilter,
                        ['All', 'Male', 'Female', 'Other'],
                        (v) {
                          setState(() => _genderFilter = v);
                        },
                      ),
                      const SizedBox(width: 8),
                      _buildDropdownFilter(
                        'Age',
                        _ageFilter,
                        ['All', 'Child', 'Teen', 'Adult', 'Senior'],
                        (v) {
                          setState(() => _ageFilter = v);
                        },
                      ),
                      const SizedBox(width: 8),
                      _buildDropdownFilter(
                        'Source',
                        _sourceFilter,
                        ['All', 'Online', 'Walk-in'],
                        (v) {
                          setState(() => _sourceFilter = v);
                        },
                      ),
                      const SizedBox(width: 8),
                      _buildDropdownFilter(
                        'Seen by',
                        _seenByFilter,
                        ['All', 'Me'],
                        (v) {
                          setState(() => _seenByFilter = v);
                        },
                      ),
                      const SizedBox(width: 8),
                      _buildDropdownFilter(
                        'Sort',
                        _sortBy,
                        ['Recent visit', 'Name A to Z'],
                        (v) {
                          setState(() => _sortBy = v);
                        },
                      ),
                      const SizedBox(width: 10),
                      TextButton(
                        onPressed: _clearFilters,
                        child: Text(
                          'Clear Filters',
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: RxTokens.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── Patient List Cards ────────────────────────────────────────────
          Expanded(
            child: filteredPatients.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: const BoxDecoration(
                            color: RxTokens.inputFill,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.people_outline_rounded,
                            size: 48,
                            color: RxTokens.textMuted,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No patients match filters',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: RxTokens.textDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Try clearing filters or search by phone.',
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            color: RxTokens.textMuted,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.symmetric(
                      horizontal: isDesktop ? 36 : 16,
                      vertical: 8,
                    ),
                    itemCount: filteredPatients.length,
                    itemBuilder: (context, idx) {
                      final p = filteredPatients[idx];
                      return _DoctorPatientCard(
                        patient: p,
                        onTap: () => context.push('/doctor/patients/${p.id}'),
                        onNewRx: () => _handleNewRx(p),
                        onOldRx: () =>
                            context.push('/doctor/patients/${p.id}?tab=0'),
                        onBilling: () => _openDoctorBillingDialog(p),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDropdownFilter(
    String label,
    String currentValue,
    List<String> options,
    ValueChanged<String> onChanged,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: RxTokens.cardShadow,
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: currentValue,
          isDense: true,
          style: GoogleFonts.inter(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: RxTokens.textDark,
          ),
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 18,
            color: RxTokens.textMuted,
          ),
          items: options.map((opt) {
            return DropdownMenuItem(value: opt, child: Text('$label: $opt'));
          }).toList(),
          onChanged: (val) {
            if (val != null) onChanged(val);
          },
        ),
      ),
    );
  }
}

class _DoctorPatientCard extends StatelessWidget {
  final PatientRx patient;
  final VoidCallback onTap;
  final VoidCallback onNewRx;
  final VoidCallback onOldRx;
  final VoidCallback onBilling;

  const _DoctorPatientCard({
    required this.patient,
    required this.onTap,
    required this.onNewRx,
    required this.onOldRx,
    required this.onBilling,
  });

  @override
  Widget build(BuildContext context) {
    final isPhone = RxBreakpoints.isPhone(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: RxTokens.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(isPhone ? 12 : 16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 680;

                final infoBlock = Row(
                  children: [
                    CircleAvatar(
                      radius: isPhone ? 18 : 20,
                      backgroundColor: RxTokens.softBluePill,
                      child: Text(
                        patient.name.isNotEmpty
                            ? patient.name[0].toUpperCase()
                            : 'P',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          fontSize: isPhone ? 13 : 14,
                          color: RxTokens.primaryBlue,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            patient.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: isPhone ? 14.5 : 15.5,
                              fontWeight: FontWeight.w700,
                              color: RxTokens.textDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${patient.ageLabel} · ${patient.gender.name[0].toUpperCase()}${patient.gender.name.substring(1)} · ${RxFormatters.formatPhone(patient.phone)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: isPhone ? 12 : 12.5,
                              color: RxTokens.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );

                if (isWide) {
                  final actionsBlock = Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      RxPrimaryButton(
                        label: 'New Rx',
                        icon: Icons.edit_note_rounded,
                        height: 36,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        onPressed: onNewRx,
                      ),
                      _buildSubtleBtn(
                        label: 'Old Rx',
                        icon: Icons.history_rounded,
                        onTap: onOldRx,
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFE8F1FC),
                          foregroundColor: const Color(0xFF034DA2),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(
                          Icons.receipt_long_rounded,
                          size: 16,
                          color: Color(0xFF034DA2),
                        ),
                        label: Text(
                          'Billing',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF034DA2),
                          ),
                        ),
                        onPressed: onBilling,
                      ),
                    ],
                  );
                  return Row(
                    children: [
                      Expanded(child: infoBlock),
                      const SizedBox(width: 16),
                      actionsBlock,
                    ],
                  );
                }

                // Mobile: Minimal 1-row 3-button action bar
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    infoBlock,
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildCompactCardBtn(
                            label: 'New Rx',
                            icon: Icons.edit_note_rounded,
                            bg: RxTokens.primaryBlue,
                            fg: Colors.white,
                            onTap: onNewRx,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _buildCompactCardBtn(
                            label: 'Old Rx',
                            icon: Icons.history_rounded,
                            bg: RxTokens.inputFill,
                            fg: RxTokens.textDark,
                            onTap: onOldRx,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _buildCompactCardBtn(
                            label: 'Billing',
                            icon: Icons.receipt_long_rounded,
                            bg: const Color(0xFFE8F1FC),
                            fg: const Color(0xFF034DA2),
                            onTap: onBilling,
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactCardBtn({
    required String label,
    required IconData icon,
    required Color bg,
    required Color fg,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 34,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        onPressed: onTap,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 4),
              Text(
                label,
                maxLines: 1,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSubtleBtn({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: RxTokens.inputFill,
        foregroundColor: RxTokens.textDark,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: Icon(icon, size: 15, color: RxTokens.textDark),
      label: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: RxTokens.textDark,
        ),
      ),
      onPressed: onTap,
    );
  }
}

/// Doctor Quick Bill Dialog (The 4th Action)
class _DoctorQuickBillDialog extends ConsumerStatefulWidget {
  final PatientRx patient;

  const _DoctorQuickBillDialog({required this.patient});

  @override
  ConsumerState<_DoctorQuickBillDialog> createState() =>
      _DoctorQuickBillDialogState();
}

class DispensedTabletItem {
  final MedicineRx medicine;
  final int quantity;
  final double totalCost;

  const DispensedTabletItem({
    required this.medicine,
    required this.quantity,
    required this.totalCost,
  });
}

class _DoctorQuickBillDialogState
    extends ConsumerState<_DoctorQuickBillDialog> {
  // ── 7 Clinical Billing Categories (Exact Match with Rx Studio) ─────────────
  final _regFeeCtrl = TextEditingController(text: '100');
  late final TextEditingController _consultationFeeCtrl;
  final _medicineFeeCtrl = TextEditingController(text: '0');
  final _procedureFeeCtrl = TextEditingController(text: '0');
  final _xrayFeeCtrl = TextEditingController(text: '0');
  final _admissionFeeCtrl = TextEditingController(text: '0');
  final _otherFeeCtrl = TextEditingController(text: '0');

  // Actual tablets / pharmacy dispenser
  final List<DispensedTabletItem> _dispensedMeds = [];
  bool _showMedicinePicker = false;
  MedicineRx? _selectedMedicine;
  final _tabletQtyCtrl = TextEditingController(text: '10');

  @override
  void initState() {
    super.initState();
    final doctor = ref.read(doctorSessionProvider);
    _consultationFeeCtrl = TextEditingController(
      text: doctor.defaultConsultationFee.toStringAsFixed(0),
    );

    final allBills = ref.read(billsStreamProvider).value ?? [];
    final todayYMD = DateTime.now().toIso8601String().split('T')[0];

    // Check if patient already has a bill from today
    final existingBill = allBills.where((b) {
      return b.patientId == widget.patient.id &&
          b.date == todayYMD &&
          b.paymentStatus == PaymentStatus.pending;
    }).firstOrNull;

    if (existingBill != null) {
      double reg = 0,
          consult = 0,
          med = 0,
          proc = 0,
          xray = 0,
          adm = 0,
          other = 0;
      for (final item in existingBill.items) {
        switch (item.category) {
          case BillCategory.registration:
            reg += item.amount;
            break;
          case BillCategory.consultation:
            consult += item.amount;
            break;
          case BillCategory.medicine:
            med += item.amount;
            break;
          case BillCategory.procedure:
            proc += item.amount;
            break;
          case BillCategory.xray:
            xray += item.amount;
            break;
          case BillCategory.surgery:
            adm += item.amount;
            break;
          case BillCategory.others:
            if (item.name.toLowerCase().contains('admission')) {
              adm += item.amount;
            } else {
              other += item.amount;
            }
            break;
        }
      }
      if (reg > 0) _regFeeCtrl.text = reg.toStringAsFixed(0);
      if (consult > 0) _consultationFeeCtrl.text = consult.toStringAsFixed(0);
      if (med > 0) _medicineFeeCtrl.text = med.toStringAsFixed(0);
      if (proc > 0) _procedureFeeCtrl.text = proc.toStringAsFixed(0);
      if (xray > 0) _xrayFeeCtrl.text = xray.toStringAsFixed(0);
      if (adm > 0) _admissionFeeCtrl.text = adm.toStringAsFixed(0);
      if (other > 0) _otherFeeCtrl.text = other.toStringAsFixed(0);
    }
  }

  @override
  void dispose() {
    _regFeeCtrl.dispose();
    _consultationFeeCtrl.dispose();
    _medicineFeeCtrl.dispose();
    _procedureFeeCtrl.dispose();
    _xrayFeeCtrl.dispose();
    _admissionFeeCtrl.dispose();
    _otherFeeCtrl.dispose();
    _tabletQtyCtrl.dispose();
    super.dispose();
  }

  void _syncMedicineFee() {
    final sum = _dispensedMeds.fold<double>(0.0, (s, m) => s + m.totalCost);
    _medicineFeeCtrl.text = sum.toStringAsFixed(0);
  }

  double get _totalAmount {
    final reg = double.tryParse(_regFeeCtrl.text) ?? 0;
    final consult = double.tryParse(_consultationFeeCtrl.text) ?? 0;
    final med = double.tryParse(_medicineFeeCtrl.text) ?? 0;
    final proc = double.tryParse(_procedureFeeCtrl.text) ?? 0;
    final xray = double.tryParse(_xrayFeeCtrl.text) ?? 0;
    final adm = double.tryParse(_admissionFeeCtrl.text) ?? 0;
    final other = double.tryParse(_otherFeeCtrl.text) ?? 0;
    return reg + consult + med + proc + xray + adm + other;
  }

  Future<void> _submitBill() async {
    final reg = double.tryParse(_regFeeCtrl.text) ?? 0;
    final consult = double.tryParse(_consultationFeeCtrl.text) ?? 0;
    final med = double.tryParse(_medicineFeeCtrl.text) ?? 0;
    final proc = double.tryParse(_procedureFeeCtrl.text) ?? 0;
    final xray = double.tryParse(_xrayFeeCtrl.text) ?? 0;
    final adm = double.tryParse(_admissionFeeCtrl.text) ?? 0;
    final other = double.tryParse(_otherFeeCtrl.text) ?? 0;

    final doctor = ref.read(doctorSessionProvider);

    final billItems = <BillLineItem>[
      if (reg > 0)
        BillLineItem(
          id: 'item_reg',
          category: BillCategory.registration,
          name: 'Registration Fee',
          amount: reg,
        ),
      if (consult > 0)
        BillLineItem(
          id: 'item_doc',
          category: BillCategory.consultation,
          name: 'Consultation Fee (${doctor.name})',
          amount: consult,
        ),
      if (_dispensedMeds.isNotEmpty)
        ..._dispensedMeds.map((d) {
          return BillLineItem(
            id: 'item_med_${d.medicine.id}_${DateTime.now().millisecondsSinceEpoch}',
            category: BillCategory.medicine,
            name: '${d.medicine.brandName} (${d.quantity} ${d.medicine.form}s)',
            amount: d.totalCost,
          );
        })
      else if (med > 0)
        BillLineItem(
          id: 'item_med',
          category: BillCategory.medicine,
          name: 'Prescribed Medications Charges',
          amount: med,
        ),
      if (proc > 0)
        BillLineItem(
          id: 'item_prc',
          category: BillCategory.procedure,
          name: 'Clinical Procedure Fee',
          amount: proc,
        ),
      if (xray > 0)
        BillLineItem(
          id: 'item_xry',
          category: BillCategory.xray,
          name: 'X-Ray / Scan Fee',
          amount: xray,
        ),
      if (adm > 0)
        BillLineItem(
          id: 'item_adm',
          category: BillCategory.others,
          name: 'Admission Charges',
          amount: adm,
        ),
      if (other > 0)
        BillLineItem(
          id: 'item_oth',
          category: BillCategory.others,
          name: 'Other Services Charges',
          amount: other,
        ),
    ];

    if (billItems.isEmpty) return;

    final todayYMD = DateTime.now().toIso8601String().split('T')[0];
    final billingService = ref.read(billingServiceProvider);
    final allBills = ref.read(billsStreamProvider).value ?? [];

    final existingBill = allBills.where((b) {
      return b.patientId == widget.patient.id &&
          b.date == todayYMD &&
          b.paymentStatus == PaymentStatus.pending;
    }).firstOrNull;

    final String activeBillId;
    if (existingBill != null) {
      activeBillId = existingBill.id;
      await billingService.updateItems(existingBill.id, billItems);
    } else {
      final billId = await billingService.generateNextBillId(todayYMD);
      activeBillId = billId;
      final bill = BillRx(
        id: billId,
        patientId: widget.patient.id,
        patientName: widget.patient.name,
        patientPhone: widget.patient.phone,
        doctorName: doctor.name,
        doctorSpecialty: doctor.specialty,
        date: todayYMD,
        items: billItems,
        totalAmount: _totalAmount,
        paymentStatus: PaymentStatus.pending,
        isPreConsultation: false,
        isSeenByReceptionist: false,
        createdAt: DateTime.now(),
      );
      await billingService.createBill(bill);
    }

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existingBill != null
                ? 'Bill $activeBillId updated with charges and synced!'
                : 'Bill $activeBillId generated and sent to reception desk!',
          ),
          backgroundColor: const Color(0xFF15803D),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final doctor = ref.watch(doctorSessionProvider);
    final allMedicines = ref.watch(medicinesStreamProvider).value ?? [];

    return Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ────────────────────────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: RxTokens.softBluePill,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.receipt_long_rounded,
                      color: RxTokens.primaryBlue,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Add Doctor Billing',
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: RxTokens.textDark,
                        ),
                      ),
                      Text(
                        '${widget.patient.name} · Dr. ${doctor.name}',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: RxTokens.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(
                  Icons.close_rounded,
                  color: RxTokens.textMuted,
                ),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: RxTokens.borderLight),
          const SizedBox(height: 14),

          // ── Body: Exact Rx Billing Breakdown Structure ────────────────────
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Section Header: "Billing breakdown" + "Total: ₹..."
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Billing breakdown',
                        style: GoogleFonts.inter(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        'Total: ₹${_totalAmount.toStringAsFixed(0)}',
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF034DA2),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // White Card with Identical Rx Rows
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0A0F172A),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        // Row 1: Registration fee
                        _buildBillingRow(
                          label: 'Registration fee',
                          controller: _regFeeCtrl,
                        ),
                        // Row 2: Consultation fee
                        _buildBillingRow(
                          label: 'Consultation fee (${doctor.name})',
                          controller: _consultationFeeCtrl,
                        ),
                        // Row 3: Prescribed medications + Add actual tablets button
                        _buildBillingRow(
                          label: 'Prescribed medications',
                          controller: _medicineFeeCtrl,
                          badge: InkWell(
                            onTap: () {
                              setState(() {
                                _showMedicinePicker = !_showMedicinePicker;
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: _showMedicinePicker
                                    ? const Color(0xFF034DA2)
                                    : const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _showMedicinePicker
                                        ? Icons.keyboard_arrow_up
                                        : Icons.medication_outlined,
                                    size: 13,
                                    color: _showMedicinePicker
                                        ? Colors.white
                                        : const Color(0xFF034DA2),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _dispensedMeds.isNotEmpty
                                        ? '${_dispensedMeds.length} added · Add tablets'
                                        : '+ Add tablets',
                                    style: GoogleFonts.inter(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: _showMedicinePicker
                                          ? Colors.white
                                          : const Color(0xFF034DA2),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Inline Tablet Picker Box
                        if (_showMedicinePicker) ...[
                          _buildMedicineSelectorBox(allMedicines),
                        ],

                        // Dispensed Tablets List
                        if (_dispensedMeds.isNotEmpty) ...[
                          _buildDispensedMedsList(),
                        ],

                        // Row 4: Clinical procedure fee
                        _buildBillingRow(
                          label: 'Clinical procedure fee',
                          controller: _procedureFeeCtrl,
                        ),
                        // Row 5: X-Ray / Scan fee
                        _buildBillingRow(
                          label: 'X-Ray / Scan fee',
                          controller: _xrayFeeCtrl,
                        ),
                        // Row 6: Admission charges
                        _buildBillingRow(
                          label: 'Admission charges',
                          controller: _admissionFeeCtrl,
                        ),
                        // Row 7: Other services charges
                        _buildBillingRow(
                          label: 'Other services charges',
                          controller: _otherFeeCtrl,
                        ),

                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8.0),
                          child: Divider(height: 1, color: Color(0xFFE2E8F0)),
                        ),

                        // Bottom Total Row inside card
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Estimated Total Bill (Queues to Reception)',
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF475569),
                              ),
                            ),
                            Text(
                              '₹${_totalAmount.toStringAsFixed(0)}',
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
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),
          const Divider(height: 1, color: RxTokens.borderLight),
          const SizedBox(height: 14),

          // ── Footer ────────────────────────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total Amount Due',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: RxTokens.textMuted,
                    ),
                  ),
                  Text(
                    RxFormatters.formatCurrency(_totalAmount),
                    style: GoogleFonts.firaCode(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: RxTokens.primaryBlue,
                    ),
                  ),
                ],
              ),
              RxPrimaryButton(
                label: 'Send Bill to Reception',
                icon: Icons.check_circle_outline_rounded,
                height: 44,
                onPressed: _totalAmount > 0 ? _submitBill : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBillingRow({
    required String label,
    required TextEditingController controller,
    Widget? badge,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF334155),
                ),
              ),
              if (badge != null) ...[const SizedBox(width: 8), badge],
            ],
          ),
          Container(
            width: 125,
            height: 35,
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
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textAlign: TextAlign.right,
                    onChanged: (_) => setState(() {}),
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0F172A),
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

  Widget _buildMedicineSelectorBox(List<MedicineRx> allMedicines) {
    final qty = int.tryParse(_tabletQtyCtrl.text) ?? 10;
    final itemTotal = (_selectedMedicine != null)
        ? (_selectedMedicine!.pricePerUnit * qty)
        : 0.0;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Select medicine / tablets from pharmacy stock:',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF166534),
                ),
              ),
              InkWell(
                onTap: () => setState(() => _showMedicinePicker = false),
                child: const Icon(
                  Icons.close,
                  size: 14,
                  color: Color(0xFF166534),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              // Medicine Autocomplete search picker
              Expanded(
                flex: 4,
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFF86EFAC)),
                  ),
                  child: Autocomplete<MedicineRx>(
                    optionsBuilder: (textEditingValue) {
                      if (textEditingValue.text.isEmpty) {
                        return allMedicines.take(8);
                      }
                      final q = textEditingValue.text.toLowerCase();
                      return allMedicines
                          .where(
                            (m) =>
                                m.brandName.toLowerCase().contains(q) ||
                                m.genericName.toLowerCase().contains(q),
                          )
                          .take(25);
                    },
                    displayStringForOption: (m) =>
                        '${m.brandName} (${m.form}, ${m.strength}) · ₹${m.pricePerUnit.toStringAsFixed(1)}',
                    onSelected: (MedicineRx selected) {
                      setState(() => _selectedMedicine = selected);
                    },
                    fieldViewBuilder:
                        (context, controller, focusNode, onFieldSubmitted) {
                          return TextField(
                            controller: controller,
                            focusNode: focusNode,
                            style: GoogleFonts.inter(fontSize: 11.5),
                            decoration: InputDecoration(
                              hintText: _selectedMedicine != null
                                  ? '${_selectedMedicine!.brandName} (${_selectedMedicine!.form})'
                                  : 'Search medicine brand or generic...',
                              hintStyle: GoogleFonts.inter(
                                fontSize: 11.5,
                                color: const Color(0xFF64748B),
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 8,
                              ),
                              prefixIcon: const Icon(
                                Icons.search,
                                size: 14,
                                color: Color(0xFF166534),
                              ),
                            ),
                          );
                        },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Tablets count
              Container(
                width: 84,
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFF86EFAC)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _tabletQtyCtrl,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    Text(
                      'tabs',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Add button
              ElevatedButton.icon(
                onPressed: _selectedMedicine != null
                    ? () {
                        final q = int.tryParse(_tabletQtyCtrl.text) ?? 1;
                        if (q <= 0) return;
                        final cost = _selectedMedicine!.pricePerUnit * q;
                        setState(() {
                          _dispensedMeds.add(
                            DispensedTabletItem(
                              medicine: _selectedMedicine!,
                              quantity: q,
                              totalCost: cost,
                            ),
                          );
                          _syncMedicineFee();
                        });
                      }
                    : null,
                icon: const Icon(Icons.add_rounded, size: 14),
                label: Text(
                  itemTotal > 0
                      ? '+ Add (₹${itemTotal.toStringAsFixed(0)})'
                      : '+ Add',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF16A34A),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                  elevation: 0,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDispensedMedsList() {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: _dispensedMeds.asMap().entries.map((entry) {
          final idx = entry.key;
          final item = entry.value;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 3.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.medication,
                      size: 13,
                      color: Color(0xFF16A34A),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${item.medicine.brandName} (${item.quantity} ${item.medicine.form}s @ ₹${item.medicine.pricePerUnit.toStringAsFixed(1)})',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1E293B),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Text(
                      '₹${item.totalCost.toStringAsFixed(0)}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF034DA2),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () {
                        setState(() {
                          _dispensedMeds.removeAt(idx);
                          _syncMedicineFee();
                        });
                      },
                      child: const Padding(
                        padding: EdgeInsets.all(2.0),
                        child: Icon(
                          Icons.delete_outline,
                          size: 14,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
