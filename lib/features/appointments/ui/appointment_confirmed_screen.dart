import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/models/appointment_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/info_row.dart';
import '../../../shared/widgets/primary_button.dart';

/// Confirmation screen displayed after booking with spring checkmark and details card.
class AppointmentConfirmedScreen extends StatefulWidget {
  final Appointment appointment;

  const AppointmentConfirmedScreen({
    super.key,
    required this.appointment,
  });

  @override
  State<AppointmentConfirmedScreen> createState() =>
      _AppointmentConfirmedScreenState();
}

class _AppointmentConfirmedScreenState
    extends State<AppointmentConfirmedScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl;
  late final Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _scaleAnim = CurvedAnimation(
      parent: _animCtrl,
      curve: Curves.elasticOut,
    );
    _animCtrl.forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final apt = widget.appointment;
    final isPending = apt.status == AppointmentStatus.pending;
    final dateStr = DateFormat('EEEE, d MMMM yyyy').format(apt.dateTime);
    final timeStr = DateFormat('h:mm a').format(apt.dateTime);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 20),

              // ── Animated Elastic Icon ─────────────────────────────────────
              ScaleTransition(
                scale: _scaleAnim,
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: isPending ? const Color(0xFFFEF3C7) : const Color(0xFFDCFCE7),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isPending ? Icons.hourglass_top_rounded : Icons.check_circle_rounded,
                    color: isPending ? const Color(0xFFD97706) : const Color(0xFF16A34A),
                    size: 54,
                  ),
                ),
              ),
              const SizedBox(height: 20),

              Text(
                isPending ? 'Appointment Requested! ⏳' : 'Appointment Confirmed! 🎉',
                style: GoogleFonts.inter(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textDark,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                isPending
                    ? 'Your appointment request has been submitted. Dr. ${apt.doctor.name} and reception are reviewing it and will confirm shortly.'
                    : 'Your clinic visit has been successfully scheduled.',
                style: AppTextStyles.caption.copyWith(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),

              // ── Booking Summary Card ──────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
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
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            'Booking Summary',
                            style: AppTextStyles.titleSmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isPending) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3.5,
                                ),
                                margin: const EdgeInsets.only(right: 6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Pending',
                                  style: GoogleFonts.inter(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFFB45309),
                                  ),
                                ),
                              ),
                            ],
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                apt.bookingRef,
                                style: GoogleFonts.firaCode(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Divider(
                      height: 1,
                      color: AppColors.divider.withValues(alpha: 0.7),
                    ),
                    const SizedBox(height: 14),
                    InfoRow(
                      icon: Icons.person_outline_rounded,
                      text: '${apt.doctor.name} (${apt.doctor.specialty})',
                      iconColor: AppColors.primary,
                      textStyle: AppTextStyles.body.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    InfoRow(
                      icon: Icons.calendar_today_rounded,
                      text: dateStr,
                      iconColor: AppColors.primary,
                      textStyle: AppTextStyles.body.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    InfoRow(
                      icon: Icons.access_time_rounded,
                      text: timeStr,
                      iconColor: AppColors.secondary,
                      textStyle: AppTextStyles.body.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    InfoRow(
                      icon: Icons.location_on_rounded,
                      text: apt.locationName,
                      iconColor: const Color(0xFFE65100),
                      textStyle: AppTextStyles.body.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (apt.locationAddress.isNotEmpty &&
                        apt.locationAddress != apt.locationName &&
                        !apt.locationAddress.startsWith('http'))
                      Padding(
                        padding: const EdgeInsets.only(left: 24, top: 2),
                        child: Text(
                          apt.locationAddress,
                          style: AppTextStyles.caption.copyWith(
                            fontSize: 11.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    const SizedBox(height: 6),
                    InfoRow(
                      icon: Icons.badge_outlined,
                      text: 'Patient: ${apt.patientName}',
                      iconColor: AppColors.textMuted,
                    ),
                    if (apt.reasonForVisit != null) ...[
                      const SizedBox(height: 6),
                      InfoRow(
                        icon: Icons.chat_bubble_outline_rounded,
                        text: 'Reason: ${apt.reasonForVisit}',
                        iconColor: AppColors.textMuted,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── Reminder Banner ───────────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.noteBannerBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.noteBannerIcon.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      size: 18,
                      color: AppColors.noteBannerIcon,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Please arrive 10 minutes prior to your consultation time.',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.noteBannerText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ── Buttons ───────────────────────────────────────────────────
              PrimaryButton(
                label: 'View Appointment Details',
                onPressed: () {
                  context.pushReplacement('/appointments/${apt.id}');
                },
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  try {
                    final event = Event(
                      title: 'ILAR Clinic Visit – ${apt.doctor.name}',
                      description: apt.reasonForVisit ??
                          'Medical Consultation with ${apt.doctor.name} (${apt.doctor.specialty}). Booking Ref: ${apt.bookingRef}',
                      location: '${apt.locationName}, ${apt.locationAddress}',
                      startDate: apt.dateTime,
                      endDate: apt.dateTime.add(const Duration(minutes: 30)),
                      allDay: false,
                    );
                    final success = await Add2Calendar.addEvent2Cal(event);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          success
                              ? 'Appointment added to your calendar!'
                              : 'Opened calendar to save appointment.',
                        ),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  } catch (e) {
                    debugPrint('Add to calendar error: $e');
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Appointment details ready for your calendar.'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  side: const BorderSide(color: AppColors.primary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(
                  Icons.event_available_rounded,
                  size: 18,
                  color: AppColors.primary,
                ),
                label: Text(
                  'Add to Calendar',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => context.go('/home'),
                child: Text(
                  'Back to Home',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
