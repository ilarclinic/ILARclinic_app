import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/providers/doctors_schedule_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/initials_avatar.dart';
import '../../providers/receptionist_doctor_scope_provider.dart';
import '../breakpoints.dart';
import '../shared/rx_ui.dart';

/// Post-login Doctor Selection gate for Receptionists.
/// Scopes Queue, Billing, Surgeries, and New Patient to the chosen doctor
/// (or All Doctors), with instant switching available anytime in Shell/Profile/Filters.
class ReceptionistDoctorSelectScreen extends ConsumerWidget {
  final VoidCallback? onDoctorChosen;

  const ReceptionistDoctorSelectScreen({super.key, this.onDoctorChosen});

  Future<void> _pickDoctor(
    BuildContext context,
    WidgetRef ref, {
    String? doctorId,
    String? doctorName,
  }) async {
    await ref.read(receptionistDoctorScopeProvider.notifier).selectDoctor(
          doctorId: doctorId,
          doctorName: doctorName,
        );
    if (onDoctorChosen != null) {
      onDoctorChosen!();
      return;
    }
    if (context.mounted) {
      context.go('/receptionist/new-patient');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doctors = ref.watch(liveDoctorsProvider);
    final activeScope = ref.watch(receptionistDoctorScopeProvider);
    final isPhone = RxBreakpoints.isPhone(context);

    return Scaffold(
      backgroundColor: RxTokens.canvasBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isPhone ? 18 : 36,
              vertical: 24,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const AppLogo(size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ILAR CLINIC RECEPTION',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                                letterSpacing: 1.1,
                              ),
                            ),
                            Text(
                              'Select Doctor Desk',
                              style: GoogleFonts.inter(
                                fontSize: isPhone ? 21 : 24,
                                fontWeight: FontWeight.w800,
                                color: RxTokens.textDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Choose which doctor\'s queue, billing, and surgeries you want to manage first. You can switch doctors anytime from the top bar, filters, or profile.',
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      color: RxTokens.textMuted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 22),

                  ...doctors.map((doc) {
                    final isSelected = activeScope.doctorId == doc.id;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => _pickDoctor(
                            context,
                            ref,
                            doctorId: doc.id,
                            doctorName: doc.name,
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.primary
                                    : const Color(0xFFE2E8F0),
                                width: isSelected ? 1.8 : 1,
                              ),
                              boxShadow: RxTokens.cardShadow,
                            ),
                            child: Row(
                              children: [
                                ClipOval(
                                  child: Image.asset(
                                    doc.photoAsset,
                                    width: 52,
                                    height: 52,
                                    fit: BoxFit.cover,
                                    alignment: Alignment.topCenter,
                                    errorBuilder: (_, _, _) =>
                                        InitialsAvatar.forDoctor(
                                      doc.initials,
                                      size: 52,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            doc.name,
                                            style: GoogleFonts.inter(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w700,
                                              color: RxTokens.textDark,
                                            ),
                                          ),
                                          if (doc.roleTag.trim().isNotEmpty)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppColors.primary
                                                    .withValues(alpha: 0.1),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                doc.roleTag,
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
                                        doc.specialty,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.inter(
                                          fontSize: 13,
                                          color: RxTokens.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  size: 16,
                                  color: AppColors.primary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),

                  const SizedBox(height: 4),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: RxTokens.textDark,
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(
                      Icons.groups_rounded,
                      color: AppColors.primary,
                    ),
                    label: Text(
                      'All Doctors (Full Clinic Desk)',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () => _pickDoctor(
                      context,
                      ref,
                      doctorId: null,
                      doctorName: null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
