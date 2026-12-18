import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/models/appointment_model.dart';
import '../../../core/providers/appointments_provider.dart';
import '../../../core/providers/session_provider.dart';
import '../../../core/services/brevo_email_service.dart';
import '../../../core/services/clinic_notification_service.dart';
import '../../../receptionist/ui/breakpoints.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';
import '../../data/models/doctor_profile_rx.dart';
import '../../providers/doctor_providers.dart';
import '../../providers/doctor_session_provider.dart';
import 'doctor_clinics_manager_card.dart';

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
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final isTwoColumn = width >= 760;
            final horizontalPadding = isPhone ? (width < 360 ? 12.0 : 16.0) : 24.0;

            final credentialsCard = _buildCredentialsCard(
              doctor: doctor,
              isPhone: isPhone,
              isNarrow: width < 400,
            );
            final clinicsCard = DoctorClinicsManagerCard(doctor: doctor);
            final unavailableCard = _buildUnavailableDatesCard(
              doctor: doctor,
              unavailListAsync: unavailListAsync,
              isPhone: isPhone,
            );
            final logoutCard = _buildLogoutCard(
              context: context,
              isNarrow: width < 440,
            );

            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: isPhone ? 16 : 20,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: RxBreakpoints.maxContentWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Text(
                        'Doctor Profile & Settings',
                        style: GoogleFonts.inter(
                          fontSize: isPhone ? 21 : 26,
                          fontWeight: FontWeight.w700,
                          color: RxTokens.textDark,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Clinical credentials, clinic locations, and consultation availability',
                        style: GoogleFonts.inter(
                          fontSize: isPhone ? 12.5 : 13,
                          color: RxTokens.textSubtle,
                        ),
                      ),
                      const SizedBox(height: 18),

                      if (isTwoColumn) ...[
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: credentialsCard),
                              const SizedBox(width: 20),
                              Expanded(child: clinicsCard),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        unavailableCard,
                        const SizedBox(height: 20),
                        _buildPromotionsCard(context),
                        const SizedBox(height: 20),
                        logoutCard,
                      ] else ...[
                        _buildMobileInsightsCard(context),
                        const SizedBox(height: 16),
                        credentialsCard,
                        const SizedBox(height: 16),
                        clinicsCard,
                        const SizedBox(height: 16),
                        unavailableCard,
                        const SizedBox(height: 16),
                        _buildPromotionsCard(context),
                        const SizedBox(height: 16),
                        logoutCard,
                      ],
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildMobileInsightsCard(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => context.go('/doctor/insights'),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF034DA2), Color(0xFF1D4ED8)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF034DA2).withValues(alpha: 0.22),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.insights_rounded,
                  size: 24,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Practice Insights',
                      style: GoogleFonts.inter(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'View patient volume, prescriptions & clinic analytics',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPromotionsCard(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => context.go('/doctor/promotions'),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: RxTokens.cardShadow,
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.campaign_rounded,
                  size: 22,
                  color: RxTokens.primaryBlue,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Promotions & Campaigns',
                      style: GoogleFonts.inter(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: RxTokens.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Send clinic updates & health campaigns to patients',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: RxTokens.textSubtle,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: RxTokens.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCredentialsCard({
    required DoctorProfileRx doctor,
    required bool isPhone,
    required bool isNarrow,
  }) {
    final feeInput = SizedBox(
      width: isPhone ? null : 120,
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
    );

    final saveBtn = ElevatedButton.icon(
      onPressed: () {
        final fee = double.tryParse(_feeCtrl.text.trim()) ??
            doctor.defaultConsultationFee;
        ref.read(doctorSessionProvider.notifier).updateConsultationFee(fee);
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
          vertical: 11,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );

    return RxCard(
      padding: EdgeInsets.all(isNarrow ? 16 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: isPhone ? 28 : 34,
                backgroundColor: const Color(0xFF034DA2),
                child: Text(
                  doctor.name
                      .replaceFirst('Dr. ', '')
                      .substring(0, 2)
                      .toUpperCase(),
                  style: GoogleFonts.inter(
                    fontSize: isPhone ? 18 : 22,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              SizedBox(width: isPhone ? 14 : 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          doctor.name,
                          style: GoogleFonts.inter(
                            fontSize: isPhone ? 16.5 : 18,
                            fontWeight: FontWeight.w700,
                            color: RxTokens.textDark,
                          ),
                        ),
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
          const SizedBox(height: 18),
          const Divider(height: 1, color: RxTokens.inputBorder),
          const SizedBox(height: 16),
          if (isPhone) ...[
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
                fontSize: 11.5,
                color: RxTokens.textSubtle,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: feeInput),
                const SizedBox(width: 10),
                saveBtn,
              ],
            ),
          ] else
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
                const SizedBox(width: 12),
                feeInput,
                const SizedBox(width: 10),
                saveBtn,
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildUnavailableDatesCard({
    required DoctorProfileRx doctor,
    required AsyncValue<List<dynamic>> unavailListAsync,
    required bool isPhone,
  }) {
    return RxCard(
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
                onPressed: () => _showMarkUnavailableDialog(context, doctor),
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
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Error loading unavailable dates: $e'),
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
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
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
                              foregroundColor: const Color(0xFF034DA2),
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
                              await ClinicNotificationService.onDoctorReopenedDate(
                                doctorId: doctor.id,
                                doctorName: doctor.name,
                                date: item.date,
                              );
                              await BrevoEmailService.sendDoctorUnavailableAlert(
                                doctorName: doctor.name,
                                dates: [item.date],
                                reason: '',
                                reopened: true,
                              );
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Date ${item.date} reopened for booking!',
                                    ),
                                    backgroundColor: const Color(0xFF10B981),
                                  ),
                                );
                              }
                            },
                            child: Text(isPhone ? 'Reopen' : 'Reopen for Booking'),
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
    );
  }

  Widget _buildLogoutCard({
    required BuildContext context,
    required bool isNarrow,
  }) {
    final logoutBtn = ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFDC2626),
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 11,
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
    );

    final infoRow = Row(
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
      ],
    );

    return RxCard(
      padding: EdgeInsets.all(isNarrow ? 16 : 20),
      child: isNarrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                infoRow,
                const SizedBox(height: 14),
                logoutBtn,
              ],
            )
          : Row(
              children: [
                Expanded(child: infoRow),
                const SizedBox(width: 12),
                logoutBtn,
              ],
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
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(sessionProvider.notifier).signOut();
              if (!context.mounted) return;
              context.go('/');
            },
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
                    final cleanReason = reasonCtrl.text.trim().isNotEmpty
                        ? reasonCtrl.text.trim()
                        : 'Unavailable';
                    await ref
                        .read(doctorUnavailabilityRepositoryProvider)
                        .markUnavailable(
                          doctorId: doctor.id,
                          doctorName: doctor.name,
                          dates: [formattedYMD],
                          reason: cleanReason,
                          closeBooking: true,
                          cancelAppointments: false,
                        );

                    final allApts = ref.read(appointmentsProvider);
                    final affectedBookings = allApts
                        .where((a) {
                          if (a.status == AppointmentStatus.cancelled ||
                              a.status == AppointmentStatus.completed) {
                            return false;
                          }
                          final aptYmd =
                              DateFormat('yyyy-MM-dd').format(a.dateTime);
                          return aptYmd == formattedYMD &&
                              a.doctor.id.toLowerCase() ==
                                  doctor.id.toLowerCase();
                        })
                        .map(
                          (a) => (
                            appointmentId: a.id,
                            bookingRef: a.bookingRef,
                            patientPhone: a.patientPhone,
                            patientName: a.patientName,
                            dateStr: DateFormat('EEE, d MMM · h:mm a')
                                .format(a.dateTime),
                          ),
                        )
                        .toList();

                    await ClinicNotificationService.onDoctorMarkedUnavailable(
                      doctorId: doctor.id,
                      doctorName: doctor.name,
                      dates: [formattedYMD],
                      reason: cleanReason,
                      affectedBookings: affectedBookings,
                    );
                    await BrevoEmailService.sendDoctorUnavailableAlert(
                      doctorName: doctor.name,
                      dates: [formattedYMD],
                      reason: cleanReason,
                      affectedAppointmentsCount: affectedBookings.length,
                    );

                    if (context.mounted) {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Dr. ${doctor.name} marked unavailable for $formattedYMD! Patients & reception notified.',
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
