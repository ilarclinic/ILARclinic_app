import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/doctor_model.dart';
import '../../../core/providers/doctors_schedule_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/section_header.dart';

/// Doctor detail screen showing biography, consultation hours across locations,
/// and hero photo header.
class DoctorDetailScreen extends ConsumerWidget {
  final String doctorId;

  const DoctorDetailScreen({super.key, required this.doctorId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doctor = ref.watch(liveDoctorByIdProvider(doctorId));
    final screenWidth = MediaQuery.of(context).size.width;
    // Slightly longer hero display height (~0.95 ratio, around 360-380px on typical phones)
    final imageHeight = (screenWidth * 0.95).clamp(340.0, 440.0);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: CustomScrollView(
        slivers: [
          // ── Sliver App Bar with Hero Image Header ─────────────────────────
          SliverAppBar(
            expandedHeight: imageHeight,
            pinned: true,
            backgroundColor: AppColors.primary,
            leading: IconButton(
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.35),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              onPressed: () => context.pop(),
            ),
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    doctor.photoAsset,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: AppColors.primary,
                      alignment: Alignment.center,
                      child: Text(
                        doctor.initials,
                        style: GoogleFonts.inter(
                          fontSize: 64,
                          fontWeight: FontWeight.w800,
                          color: Colors.white.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                  ),
                  // Gradient darkener for text readability
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.2),
                          AppColors.primary.withValues(alpha: 0.95),
                        ],
                        stops: const [0.4, 0.65, 1.0],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (doctor.roleTag.trim().isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Text(
                              doctor.roleTag.trim(),
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                        Text(
                          doctor.name,
                          style: GoogleFonts.inter(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          doctor.specialtySubtitle,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          doctor.credentials,
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w400,
                            color: Colors.white.withValues(alpha: 0.75),
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Doctor Info & Schedules ───────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // About Doctor Card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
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
                        Row(
                          children: [
                            const Icon(
                              Icons.verified_user_rounded,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'About the Specialist',
                              style: AppTextStyles.titleSmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          doctor.shortBio,
                          style: AppTextStyles.body.copyWith(
                            color: AppColors.textDark.withValues(alpha: 0.8),
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Locations & Schedules
                  const SectionHeader(title: 'Consultation Hours & Locations'),
                  const SizedBox(height: 8),

                  if (doctor.schedule.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            size: 20,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Consultation clinics and timings have not been configured yet.',
                              style: AppTextStyles.body.copyWith(
                                color: AppColors.textMuted,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...doctor.schedule.map((session) {
                      return _SessionCard(session: session);
                    }),

                  const SizedBox(height: 24),

                  // Book Button
                  PrimaryButton(
                    label:
                        'Book Consultation with ${doctor.name.split(' ').first}',
                    onPressed: () {
                      context.push('/book?doctorId=${doctor.id}');
                    },
                  ),
                  const SizedBox(height: 36),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  final DoctorSession session;

  const _SessionCard({required this.session});

  @override
  Widget build(BuildContext context) {
    final isUnavailable = session.temporarilyUnavailable;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isUnavailable
            ? Colors.white.withValues(alpha: 0.7)
            : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isUnavailable
              ? AppColors.cardBorder.withValues(alpha: 0.5)
              : AppColors.cardBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isUnavailable
                      ? Colors.grey.withValues(alpha: 0.15)
                      : AppColors.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.location_on_rounded,
                  size: 18,
                  color: isUnavailable ? Colors.grey : AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.locationName,
                      style: AppTextStyles.titleSmall.copyWith(
                        color: isUnavailable
                            ? AppColors.textMuted
                            : AppColors.textDark,
                      ),
                    ),
                    if (session.address.isNotEmpty &&
                        session.address != session.locationName &&
                        !session.address.startsWith('http')) ...[
                      const SizedBox(height: 2),
                      Text(
                        session.address,
                        style: AppTextStyles.caption.copyWith(fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
              if (isUnavailable)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.tagUnavailableBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Unavailable',
                    style: GoogleFonts.inter(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.tagUnavailableText,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: AppColors.divider.withValues(alpha: 0.6)),
          const SizedBox(height: 12),
          // Days Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: isUnavailable
                  ? Colors.grey.withValues(alpha: 0.1)
                  : AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.calendar_today_rounded,
                  size: 14,
                  color: isUnavailable ? Colors.grey : AppColors.primary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    session.daysLabel,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isUnavailable ? Colors.grey : AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Visual Time Slot Chips
          Builder(
            builder: (context) {
              final rawSlots = session.timeLabel
                  .split(RegExp(r'\s*[|,\n•]+\s*'))
                  .map((s) => s.trim())
                  .where((s) => s.isNotEmpty)
                  .toList();
              final slots = rawSlots.isEmpty ? [session.timeLabel] : rawSlots;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: slots.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final slot = entry.value;
                  final lower = slot.toLowerCase();
                  final isEvening =
                      lower.contains('evening') ||
                      (lower.contains('pm') && !lower.contains('am'));
                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: idx == slots.length - 1 ? 0 : 8,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isUnavailable
                            ? Colors.grey.withValues(alpha: 0.08)
                            : (isEvening
                                  ? const Color(0xFFF5F3FF)
                                  : const Color(0xFFF0FDF4)),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isUnavailable
                              ? Colors.grey.withValues(alpha: 0.2)
                              : (isEvening
                                    ? const Color(0xFFDDD6FE)
                                    : const Color(0xFFBBF7D0)),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isEvening
                                ? Icons.nights_stay_outlined
                                : Icons.wb_sunny_outlined,
                            size: 15,
                            color: isUnavailable
                                ? Colors.grey
                                : (isEvening
                                      ? const Color(0xFF6D28D9)
                                      : const Color(0xFF15803D)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              slot,
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: isUnavailable
                                    ? Colors.grey
                                    : const Color(0xFF0F172A),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          Builder(
            builder: (context) {
              final locText = '${session.locationName} ${session.address}'
                  .toLowerCase();
              final resolvedMapUrl = session.mapUrl.trim().isNotEmpty
                  ? session.mapUrl.trim()
                  : ((locText.contains('bb road') ||
                            locText.contains('bb rd') ||
                            locText.contains('105/1'))
                        ? 'https://maps.app.goo.gl/rGD4Yh23aTX3q3eF7'
                        : '');
              if (resolvedMapUrl.isEmpty || isUnavailable) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final uri = Uri.tryParse(resolvedMapUrl);
                      if (uri != null && await canLaunchUrl(uri)) {
                        await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                      }
                    },
                    icon: const Icon(
                      Icons.directions_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    label: Text(
                      'Get Directions',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      side: const BorderSide(color: AppColors.primary),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
