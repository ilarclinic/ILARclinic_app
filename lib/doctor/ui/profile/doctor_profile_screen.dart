import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/providers/session_provider.dart';
import '../../../receptionist/ui/breakpoints.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';
import '../../data/models/doctor_profile_rx.dart';
import '../../providers/doctor_providers.dart';
import '../../providers/doctor_session_provider.dart';

class DoctorProfileScreen extends ConsumerStatefulWidget {
  const DoctorProfileScreen({super.key});

  @override
  ConsumerState<DoctorProfileScreen> createState() =>
      _DoctorProfileScreenState();
}

class _DoctorProfileScreenState extends ConsumerState<DoctorProfileScreen> {
  late TextEditingController _feeCtrl;
  bool _isEditingFee = false;

  @override
  void initState() {
    super.initState();
    final doctor = ref.read(doctorSessionProvider);
    _feeCtrl = TextEditingController(
      text: doctor.defaultConsultationFee.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _feeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final doctor = ref.watch(doctorSessionProvider);
    final unavailListAsync = ref.watch(doctorUnavailabilityStreamProvider);
    final isPhone = RxBreakpoints.isPhone(context);

    // Keep fee controller in sync when doctor switches
    if (!_isEditingFee &&
        _feeCtrl.text != doctor.defaultConsultationFee.toStringAsFixed(0)) {
      _feeCtrl.text = doctor.defaultConsultationFee.toStringAsFixed(0);
    }

    return Scaffold(
      backgroundColor: RxTokens.canvasColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isPhone ? 16 : 24,
            vertical: 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Text(
                'Doctor Profile & Settings',
                style: GoogleFonts.inter(
                  fontSize: isPhone ? 22 : 26,
                  fontWeight: FontWeight.w700,
                  color: RxTokens.textDark,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Clinical credentials, digital signature, and consultation availability',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: RxTokens.textSubtle,
                ),
              ),
              const SizedBox(height: 20),

              // Developer Quick Switcher Banner (Prominent Dev Tool)
              _buildDevDoctorSwitcher(doctor),
              const SizedBox(height: 20),

              // Credentials Card
              RxCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 36,
                          backgroundColor: const Color(0xFF034DA2),
                          child: Text(
                            doctor.name
                                .replaceFirst('Dr. ', '')
                                .substring(0, 2)
                                .toUpperCase(),
                            style: GoogleFonts.inter(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      doctor.name,
                                      style: GoogleFonts.inter(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: RxTokens.textDark,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF0FDF4),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: const Color(0xFFBBF7D0),
                                      ),
                                    ),
                                    child: Text(
                                      'Active Practice',
                                      style: GoogleFonts.inter(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF15803D),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${doctor.qualification} · ${doctor.specialtyTitle}',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: RxTokens.textSubtle,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Reg. No: ${doctor.registrationNumber} (Tamil Nadu Medical Council)',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: RxTokens.textSubtle,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const Divider(height: 1, color: RxTokens.inputBorder),
                    const SizedBox(height: 16),

                    // Consultation Fee Editor with Save Button
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Default Consultation Fee',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: RxTokens.textDark,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Auto-fills consultation charge in Quick Bill, invoices, and new prescriptions',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  color: RxTokens.textSubtle,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 120,
                          child: RxInputContainer(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            child: Row(
                              children: [
                                Text(
                                  '₹',
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: RxTokens.primary,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: TextField(
                                    controller: _feeCtrl,
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => _isEditingFee = true,
                                    decoration: const InputDecoration(
                                      border: InputBorder.none,
                                      isDense: true,
                                    ),
                                    style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: RxTokens.textDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          onPressed: () {
                            final fee =
                                double.tryParse(_feeCtrl.text.trim()) ??
                                    doctor.defaultConsultationFee;
                            ref
                                .read(doctorSessionProvider.notifier)
                                .updateConsultationFee(fee);
                            setState(() => _isEditingFee = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Consultation pricing updated to ₹${fee.toStringAsFixed(0)}!',
                                ),
                                backgroundColor: const Color(0xFF15803D),
                              ),
                            );
                          },
                          icon: const Icon(Icons.check_rounded, size: 16),
                          label: const Text('Save'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF034DA2),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Digital Signature Preview
              RxCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.draw_outlined,
                          size: 20,
                          color: RxTokens.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Prescription Digital Signature',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: RxTokens.textDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Appears automatically at the bottom of printed prescriptions and digital PDFs sent to patients.',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: RxTokens.textSubtle,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: RxTokens.inputBorder,
                          style: BorderStyle.solid,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            doctor.signatureText,
                            style: GoogleFonts.dancingScript(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${doctor.name}, ${doctor.qualification}',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: RxTokens.textDark,
                            ),
                          ),
                          Text(
                            doctor.registrationNumber,
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              color: RxTokens.textSubtle,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Unavailable Dates Manager
              RxCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.event_busy,
                          size: 20,
                          color: Color(0xFFEF4444),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Unavailable Dates & Leave',
                            style: GoogleFonts.inter(
                              fontSize: isPhone ? 13 : 14,
                              fontWeight: FontWeight.w700,
                              color: RxTokens.textDark,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: () =>
                              _showMarkUnavailableDialog(context, doctor),
                          icon: const Icon(Icons.add, size: 15),
                          label: Text(
                            isPhone ? 'Mark' : 'Mark Unavailable',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFDC2626),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: EdgeInsets.symmetric(
                              horizontal: isPhone ? 10 : 12,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Dates when your OPD is closed. Online booking is automatically blocked for patients on these dates.',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: RxTokens.textSubtle,
                      ),
                    ),
                    const SizedBox(height: 16),
                    unavailListAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, _) =>
                          Text('Error loading unavailable dates: $e'),
                      data: (list) {
                        if (list.isEmpty) {
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.check_circle_outline,
                                  color: Color(0xFF10B981),
                                  size: 18,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'No upcoming unavailable dates marked. OPD is open.',
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: RxTokens.textDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        return Column(
                          children: list.map((item) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8.0),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF2F2),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFFFECACA),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.date,
                                            style: GoogleFonts.inter(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: const Color(0xFF991B1B),
                                            ),
                                          ),
                                          if (item.reason.isNotEmpty)
                                            Text(
                                              item.reason,
                                              style: GoogleFonts.inter(
                                                fontSize: 11,
                                                color: const Color(0xFFB91C1C),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        foregroundColor:
                                            const Color(0xFF034DA2),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                      ),
                                      onPressed: () async {
                                        await ref
                                            .read(
                                              doctorUnavailabilityRepositoryProvider,
                                            )
                                            .reopenDate(doctor.id, item.date);
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Date ${item.date} reopened for booking!',
                                              ),
                                              backgroundColor:
                                                  const Color(0xFF10B981),
                                            ),
                                          );
                                        }
                                      },
                                      child: const Text('Reopen for Booking'),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Log Out Card
              RxCard(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.logout_rounded,
                        color: Color(0xFFDC2626),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Session & Security',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: RxTokens.textDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'End your doctor workstation session securely',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: RxTokens.textSubtle,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFDC2626),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: const Icon(Icons.logout_rounded, size: 16),
                      label: Text(
                        'Log Out',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      onPressed: () => _showLogoutDialog(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Log Out?',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF0F172A),
          ),
        ),
        content: Text(
          'Are you sure you want to end your doctor session and return to the login screen?',
          style: GoogleFonts.inter(fontSize: 13.5, color: const Color(0xFF64748B)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Stay',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.logout_rounded, size: 16),
            label: Text(
              'Log Out',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              ref.read(sessionProvider.notifier).signOut();
              context.go('/');
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDevDoctorSwitcher(DoctorProfileRx currentDoctor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.developer_mode,
                size: 18,
                color: Color(0xFF1D4ED8),
              ),
              const SizedBox(width: 8),
              Text(
                'DEV TOOL: Instant Doctor Switcher',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1D4ED8),
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Test the complete module as either Dr. Ramprasath (MS Ortho) or Dr. Anuradha (MS OG). Changes all fees, specialty examination blocks, formulary views, and signatures live.',
            style: GoogleFonts.inter(
              fontSize: 11,
              color: const Color(0xFF1E40AF),
              height: 1.3,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.accessibility_new, size: 16),
                  label: const Text('Dr. Ramprasath (Ortho)'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: currentDoctor.id == 'ramprasath'
                        ? const Color(0xFF034DA2)
                        : Colors.white,
                    foregroundColor: currentDoctor.id == 'ramprasath'
                        ? Colors.white
                        : const Color(0xFF034DA2),
                    elevation: 0,
                    side: const BorderSide(color: Color(0xFF034DA2)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () {
                    ref
                        .read(doctorSessionProvider.notifier)
                        .switchDoctor('ramprasath');
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.pregnant_woman, size: 16),
                  label: const Text('Dr. Anuradha (Gynae)'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: currentDoctor.id == 'anuradha'
                        ? const Color(0xFF034DA2)
                        : Colors.white,
                    foregroundColor: currentDoctor.id == 'anuradha'
                        ? Colors.white
                        : const Color(0xFF034DA2),
                    elevation: 0,
                    side: const BorderSide(color: Color(0xFF034DA2)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () {
                    ref
                        .read(doctorSessionProvider.notifier)
                        .switchDoctor('anuradha');
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showMarkUnavailableDialog(
    BuildContext context,
    DoctorProfileRx doctor,
  ) async {
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
    final reasonCtrl = TextEditingController(text: 'Personal Leave');
    final quickReasons = const [
      'Personal Leave',
      'Conference / CME',
      'Emergency Leave',
      'OT Surgeries Day',
      'Health / Sick Leave',
    ];

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final formattedYMD =
                "${selectedDate.year}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}";

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.event_busy_rounded,
                      color: Color(0xFFDC2626),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Mark Date Unavailable',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: RxTokens.textDark,
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Doctor: ${doctor.name}',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: RxTokens.textSubtle,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Select Unavailable Date:',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: RxTokens.textDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: dialogCtx,
                          initialDate: selectedDate,
                          firstDate: DateTime.now(),
                          lastDate:
                              DateTime.now().add(const Duration(days: 365)),
                        );
                        if (picked != null) {
                          setDialogState(() {
                            selectedDate = picked;
                          });
                        }
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              formattedYMD,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const Icon(
                              Icons.calendar_month_outlined,
                              size: 16,
                              color: Color(0xFF034DA2),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Reason for Leave / OPD Closure:',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: RxTokens.textDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: quickReasons.map((r) {
                        final isSel = reasonCtrl.text == r;
                        return ChoiceChip(
                          label: Text(r),
                          selected: isSel,
                          selectedColor: const Color(0xFFDC2626),
                          backgroundColor: const Color(0xFFF8FAFC),
                          labelStyle: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight:
                                isSel ? FontWeight.w600 : FontWeight.w500,
                            color:
                                isSel ? Colors.white : const Color(0xFF1E293B),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                            side: BorderSide(
                              color: isSel
                                  ? const Color(0xFFDC2626)
                                  : const Color(0xFFCBD5E1),
                            ),
                          ),
                          onSelected: (selected) {
                            if (selected) {
                              setDialogState(() {
                                reasonCtrl.text = r;
                              });
                            }
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: reasonCtrl,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF1E293B),
                      ),
                      decoration: InputDecoration(
                        hintText: 'Enter reason or notes...',
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide:
                              const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () async {
                    await ref
                        .read(doctorUnavailabilityRepositoryProvider)
                        .markUnavailable(
                          doctorId: doctor.id,
                          doctorName: doctor.name,
                          dates: [formattedYMD],
                          reason: reasonCtrl.text.trim().isNotEmpty
                              ? reasonCtrl.text.trim()
                              : 'Unavailable',
                          closeBooking: true,
                          cancelAppointments: false,
                        );
                    if (context.mounted) {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Dr. ${doctor.name} marked unavailable for $formattedYMD! Bookings blocked.',
                          ),
                          backgroundColor: const Color(0xFFDC2626),
                        ),
                      );
                    }
                  },
                  child: const Text('Confirm & Block OPD'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
