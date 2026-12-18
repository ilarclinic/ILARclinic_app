import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/models/appointment_model.dart';
import '../../../core/models/doctor_model.dart';
import '../../../core/providers/appointments_provider.dart';
import '../../../core/providers/clinic_live_config_provider.dart';
import '../../../core/providers/doctors_schedule_provider.dart';
import '../../../core/providers/live_notifications_provider.dart';
import '../../../core/providers/records_provider.dart';
import '../../../core/providers/session_provider.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/info_row.dart';
import '../../../shared/widgets/initials_avatar.dart';
import '../../../shared/widgets/status_chip.dart';

/// Patient Home Screen displaying greetings, active appointment or book banner,
/// quick action circles, and specialist list.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final phone = ref.read(sessionProvider).phone;
      if (phone.isNotEmpty) {
        ref.read(appointmentsProvider.notifier).loadForPatient(phone);
        final user = ref.read(userProvider);
        ref
            .read(prescriptionsProvider.notifier)
            .loadForPatient(phone, patientName: user.fullName);
      }
    });
  }

  String _getTimeGreeting(AppLocalizations l10n) {
    final hour = DateTime.now().hour;
    if (hour < 12) return l10n.greetingMorning;
    if (hour < 17) return l10n.greetingAfternoon;
    return l10n.greetingEvening;
  }

  Future<void> _callClinic(BuildContext context) async {
    final phone =
        ref.read(clinicInfoStreamProvider).valueOrNull?.receptionPhone ??
            '9566024185';
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri.parse('tel:${clean.isNotEmpty ? clean : "9566024185"}');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open phone dialler for $phone'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final l10n = ref.watch(appLocalizationsProvider);
    final appointments = ref.watch(appointmentsProvider);

    // Compute active upcoming appointment dynamically from state
    final now = DateTime.now();
    final upcomingAppointments = appointments.where((a) {
      final isUpcoming = a.dateTime.isAfter(now.subtract(const Duration(hours: 2)));
      final isActiveStatus = a.status == AppointmentStatus.confirmed ||
          a.status == AppointmentStatus.pending;
      return isUpcoming && isActiveStatus;
    }).toList()
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

    final activeAppointment =
        upcomingAppointments.isNotEmpty ? upcomingAppointments.first : null;
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

    final firstName = user.fullName.trim().isEmpty
        ? 'Patient'
        : user.fullName.trim().split(' ').first;

    return Scaffold(
      backgroundColor: context.isDarkMode ? context.canvasBg : AppColors.surface,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: context.primaryAccent,
          onRefresh: () async {
            final session = ref.read(sessionProvider);
            final userCurrent = ref.read(userProvider);
            await Future.wait([
              ref.read(appointmentsProvider.notifier).loadForPatient(session.phone),
              ref.read(prescriptionsProvider.notifier).loadForPatient(
                    session.phone,
                    patientName: userCurrent.fullName,
                  ),
            ]);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),

              // ── Header Row: Clinic Logo + Greeting + Bell ──────────────────
              Row(
                children: [
                  const AppLogo(size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ILAR CLINIC',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: context.textMuted,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_getTimeGreeting(l10n)}, $firstName!',
                          style: GoogleFonts.inter(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => context.push('/notifications'),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: context.cardBg,
                        shape: BoxShape.circle,
                        border: context.isDarkMode
                            ? Border.all(color: context.borderColor)
                            : null,
                        boxShadow: context.isDarkMode
                            ? null
                            : [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          const Icon(
                            Icons.notifications_none_rounded,
                            size: 22,
                            color: AppColors.primary,
                          ),
                          if (unreadCount > 0)
                            Positioned(
                              top: 10,
                              right: 11,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: AppColors.error,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── Section 2: Book Now Card OR Active Appointment Card ─────────
              if (activeAppointment == null)
                _buildNoActiveAppointmentCard(context)
              else
                _buildActiveAppointmentCard(context, activeAppointment),

              const SizedBox(height: 24),

              // ── Section 3: Quick Action Circles (from reference screenshot) ─
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _QuickCircleItem(
                      icon: Icons.bookmark_rounded,
                      label: 'Book Visit',
                      bgColor: AppColors.quickCirclePurple,
                      iconColor: AppColors.quickCirclePurpleIcon,
                      onTap: () => context.push('/book'),
                    ),
                  ),
                  Expanded(
                    child: _QuickCircleItem(
                      icon: Icons.description_rounded,
                      label: 'Prescriptions',
                      bgColor: AppColors.quickCircleBlue,
                      iconColor: AppColors.quickCircleBlueIcon,
                      onTap: () => context.go('/records'),
                    ),
                  ),
                  Expanded(
                    child: _QuickCircleItem(
                      icon: Icons.phone_in_talk_rounded,
                      label: 'Call Clinic',
                      bgColor: AppColors.quickCirclePink,
                      iconColor: AppColors.quickCirclePinkIcon,
                      onTap: () => _callClinic(context),
                    ),
                  ),
                  Expanded(
                    child: _QuickCircleItem(
                      icon: Icons.calendar_month_rounded,
                      label: 'Bookings',
                      bgColor: AppColors.quickCircleOrange,
                      iconColor: AppColors.quickCircleOrangeIcon,
                      onTap: () => context.go('/appointments'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),

              // ── Section 4: Our Doctors (from reference screenshot) ─────────
              Text(l10n.ourDoctors, style: AppTextStyles.titleMedium),
              const SizedBox(height: 12),

              ...ref.watch(liveDoctorsProvider).map((doctor) {
                return _DoctorListTile(
                  doctor: doctor,
                  onTap: () => context.push('/doctors/${doctor.id}'),
                );
              }),

              // Safe bottom padding for floating dark pill navigation bar
              const SizedBox(height: 110),
            ],
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildNoActiveAppointmentCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: context.isDarkMode
            ? Border.all(color: context.borderColor)
            : null,
        boxShadow: context.isDarkMode
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.bookmark_rounded,
                  size: 18,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'NO ACTIVE APPOINTMENTS',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Book Your Clinic Visit',
            style: GoogleFonts.inter(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: context.textPrimary,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Select your preferred specialist and consultation slot in seconds.',
            style: AppTextStyles.caption.copyWith(
              fontSize: 13,
              color: context.textMuted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            onPressed: () => context.push('/book'),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.primaryButtonBg,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(
              Icons.calendar_today_rounded,
              size: 17,
              color: Colors.white,
            ),
            label: Text(
              'Book Appointment Now',
              style: GoogleFonts.inter(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveAppointmentCard(BuildContext context, dynamic apt) {
    final dateStr = DateFormat('EEE, d MMM').format(apt.dateTime);
    final timeStr = DateFormat('h:mm a').format(apt.dateTime);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: context.isDarkMode
            ? Border.all(color: context.borderColor)
            : null,
        boxShadow: context.isDarkMode
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.15),
                    width: 1.5,
                  ),
                ),
                child: ClipOval(
                  child: Image.asset(
                    apt.doctor.photoAsset,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    errorBuilder: (_, _, _) =>
                        InitialsAvatar.forDoctor(apt.doctor.initials, size: 48),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(apt.doctor.name, style: AppTextStyles.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      apt.doctor.specialty,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.secondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              StatusChip(status: apt.status),
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: AppColors.divider.withValues(alpha: 0.6)),
          const SizedBox(height: 12),
          InfoRow(
            icon: Icons.calendar_today_rounded,
            text: '$dateStr · $timeStr',
            iconColor: context.primaryAccent,
            textStyle: AppTextStyles.body.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
          ),
          InfoRow(
            icon: Icons.location_on_rounded,
            text: apt.locationName,
            iconColor: context.secondaryAccent,
            textStyle: AppTextStyles.body.copyWith(
              fontSize: 12.5,
              color: context.textPrimary.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: GestureDetector(
              onTap: () => context.push('/appointments/${apt.id}'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  'View Details →',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: context.primaryAccent,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickCircleItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color bgColor;
  final Color iconColor;
  final VoidCallback onTap;

  const _QuickCircleItem({
    required this.icon,
    required this.label,
    required this.bgColor,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
            child: Icon(icon, size: 26, color: iconColor),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DoctorListTile extends StatelessWidget {
  final Doctor doctor;
  final VoidCallback onTap;

  const _DoctorListTile({required this.doctor, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: context.isDarkMode
              ? context.borderColor
              : AppColors.cardBorder.withValues(alpha: 0.7),
        ),
        boxShadow: context.isDarkMode
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      doctor.photoAsset,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      errorBuilder: (context, error, stackTrace) =>
                          InitialsAvatar.forDoctor(doctor.initials, size: 52),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            doctor.name,
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: context.textPrimary,
                            ),
                          ),
                          if (doctor.roleTag.trim().isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                doctor.roleTag.trim(),
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        doctor.specialty,
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                      if (doctor.credentials.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          doctor.credentials.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMuted,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
