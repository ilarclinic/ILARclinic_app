import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/models/appointment_model.dart';
import '../../../core/providers/appointments_provider.dart';
import '../../../core/providers/doctors_schedule_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/info_row.dart';
import '../../../shared/widgets/initials_avatar.dart';
import '../../../shared/widgets/status_chip.dart';

/// Appointment Details screen showing booking reference, doctor details,
/// directions, calendar, and cancellation flow.
class AppointmentDetailScreen extends ConsumerStatefulWidget {
  final String appointmentId;

  const AppointmentDetailScreen({
    super.key,
    required this.appointmentId,
  });

  @override
  ConsumerState<AppointmentDetailScreen> createState() =>
      _AppointmentDetailScreenState();
}

class _AppointmentDetailScreenState
    extends ConsumerState<AppointmentDetailScreen> {
  /// Opens the native calendar app with the appointment pre-filled as an event.
  Future<void> _addToCalendar(Appointment appointment) async {
    final event = Event(
      title: 'Appointment with ${appointment.doctor.name}',
      description:
          'ILAR Clinic Appointment\nRef: ${appointment.bookingRef}\n${appointment.doctor.specialtySubtitle}',
      location: '${appointment.locationName}, ${appointment.locationAddress}',
      startDate: appointment.dateTime,
      endDate: appointment.dateTime.add(const Duration(hours: 1)),
      iosParams: const IOSParams(reminder: Duration(minutes: 60)),
      androidParams: const AndroidParams(emailInvites: []),
    );

    final added = await Add2Calendar.addEvent2Cal(event);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            added
                ? 'Appointment added to your calendar!'
                : 'Could not open calendar. Please add manually.',
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: added ? AppColors.primary : AppColors.error,
        ),
      );
    }
  }

  Future<void> _openMaps(Appointment appointment) async {
    var link = appointment.mapUrl.trim();

    // Also check doctor's live clinic config in case link was updated or booked earlier
    if (link.isEmpty) {
      final liveDoc = ref.read(liveDoctorByIdProvider(appointment.doctor.id));
      final matchedClinic = liveDoc.schedule
          .where((s) =>
              s.locationName.toLowerCase() ==
              appointment.locationName.toLowerCase())
          .firstOrNull;
      if (matchedClinic != null && matchedClinic.mapUrl.trim().isNotEmpty) {
        link = matchedClinic.mapUrl.trim();
      }
    }

    if (link.isEmpty &&
        (appointment.locationAddress.startsWith('http://') ||
            appointment.locationAddress.startsWith('https://'))) {
      link = appointment.locationAddress.trim();
    }

    if (link.isEmpty) {
      final loc = '${appointment.locationName} ${appointment.locationAddress}'.toLowerCase();
      if (loc.contains('bb road') || loc.contains('bb rd') || loc.contains('105/1')) {
        link = 'https://maps.app.goo.gl/rGD4Yh23aTX3q3eF7';
      }
    }

    final Uri uri;
    if (link.startsWith('http://') || link.startsWith('https://')) {
      uri = Uri.parse(link);
    } else {
      final fallback = appointment.locationAddress.isNotEmpty
          ? appointment.locationAddress
          : appointment.locationName;
      final query = Uri.encodeComponent('$fallback, Chennai');
      uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
    }

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open map application'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _showCancelDialog(Appointment appointment) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Cancel Appointment?',
          style: AppTextStyles.titleMedium,
        ),
        content: Text(
          'Are you sure you want to cancel your visit with ${appointment.doctor.name} on ${DateFormat('EEE, d MMM').format(appointment.dateTime)}?',
          style: AppTextStyles.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Keep Appointment', style: AppTextStyles.muted),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              ref.read(appointmentsProvider.notifier).cancelAppointment(
                    appointment.id,
                    reason: 'Cancelled by patient',
                    existingAppointment: appointment,
                  );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Appointment has been cancelled'),
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: AppColors.error,
                ),
              );
            },
            child: const Text('Cancel Visit', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allAppointments = ref.watch(appointmentsProvider);
    final appointment = allAppointments.firstWhere(
      (a) => a.id == widget.appointmentId,
      orElse: () => allAppointments.first,
    );

    final now = DateTime.now();
    final isPast = appointment.isEffectivelyPast(now: now);
    final isUpcoming = appointment.isEffectivelyUpcoming(now: now);
    final dateStr = DateFormat('EEEE, d MMMM yyyy').format(appointment.dateTime);
    final timeStr = DateFormat('h:mm a').format(appointment.dateTime);

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: AppColors.textDark,
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Appointment Details',
          style: AppTextStyles.titleMedium,
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Status & Booking Ref Card ───────────────────────────────────
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      StatusChip(status: appointment.status),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppColors.cardBorder,
                          ),
                        ),
                        child: Text(
                          'REF: ${appointment.bookingRef}',
                          style: GoogleFonts.firaCode(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Divider(
                    height: 1,
                    color: AppColors.divider.withValues(alpha: 0.8),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      InitialsAvatar.forDoctor(
                        appointment.doctor.initials,
                        size: 52,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              appointment.doctor.name,
                              style: AppTextStyles.titleSmall.copyWith(
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              appointment.doctor.specialtySubtitle,
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.secondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              appointment.doctor.credentials,
                              style: AppTextStyles.caption.copyWith(
                                fontSize: 11,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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

            // ── Schedule & Clinic Details Card ──────────────────────────────
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Visit Information', style: AppTextStyles.titleSmall),
                  const SizedBox(height: 14),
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
                    text: appointment.locationName,
                    iconColor: const Color(0xFFE65100),
                    textStyle: AppTextStyles.body.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (appointment.locationAddress.isNotEmpty &&
                      appointment.locationAddress != appointment.locationName &&
                      !appointment.locationAddress.startsWith('http'))
                    Padding(
                      padding: const EdgeInsets.only(left: 24, top: 2),
                      child: Text(
                        appointment.locationAddress,
                        style: AppTextStyles.caption.copyWith(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  if (appointment.reasonForVisit != null &&
                      appointment.reasonForVisit!.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Divider(
                      height: 1,
                      color: AppColors.divider.withValues(alpha: 0.6),
                    ),
                    const SizedBox(height: 10),
                    InfoRow(
                      icon: Icons.chat_bubble_outline_rounded,
                      text: 'Reason: ${appointment.reasonForVisit!}',
                      iconColor: AppColors.textMuted,
                    ),
                  ],
                  if (appointment.cancelReason != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Cancellation Note: ${appointment.cancelReason}',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: const Color(0xFFB91C1C),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ── Action Buttons (Only for active upcoming appointments) ────────────────
            if (!isPast && isUpcoming) ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openMaps(appointment),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: AppColors.primary),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(
                        Icons.directions_rounded,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      label: Text(
                        'Get Directions',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _addToCalendar(appointment),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: AppColors.secondary),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(
                        Icons.event_available_rounded,
                        size: 18,
                        color: AppColors.secondary,
                      ),
                      label: Text(
                        'Add to Calendar',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.secondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => _showCancelDialog(appointment),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  side: const BorderSide(color: AppColors.error),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(
                  Icons.cancel_outlined,
                  size: 18,
                  color: AppColors.error,
                ),
                label: Text(
                  'Cancel Appointment',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.error,
                  ),
                ),
              ),
            ] else ...[
              // Past or Cancelled Appointment - No action buttons
              if (appointment.status == AppointmentStatus.cancelled) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.cancel_rounded,
                          color: Color(0xFFDC2626), size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Appointment Cancelled',
                              style: GoogleFonts.inter(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF991B1B),
                              ),
                            ),
                            if (appointment.cancelReason != null &&
                                appointment.cancelReason!.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                'Reason: ${appointment.cancelReason}',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: const Color(0xFFB91C1C),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle_outline_rounded,
                          color: Color(0xFF10B981), size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'This appointment has concluded.',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF475569),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
            const SizedBox(height: 36),
          ],
        ),
      ),
    );
  }
}
