import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/models/clinic_info_config.dart';
import '../../core/providers/clinic_live_config_provider.dart';
import '../../core/providers/session_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../doctor/providers/doctor_providers.dart';
import '../../receptionist/ui/breakpoints.dart';
import '../../receptionist/ui/shared/rx_ui.dart';

/// Pharmacist Profile & Formulary Summary screen with Sign Out.
class PharmacyProfileScreen extends ConsumerWidget {
  const PharmacyProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meds = ref.watch(medicinesStreamProvider).value ?? const [];
    final clinicInfo =
        ref.watch(clinicInfoStreamProvider).valueOrNull ?? const ClinicInfoConfig();
    final isPhone = RxBreakpoints.isPhone(context);
    final outCount = meds.where((m) => m.quantityInStock <= 0).length;
    final lowCount = meds
        .where(
          (m) =>
              m.quantityInStock > 0 &&
              m.quantityInStock <= m.lowStockThreshold,
        )
        .length;

    return Scaffold(
      backgroundColor: RxTokens.canvasColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isPhone ? 16 : 36,
            vertical: 20,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const RxPageHeader(
                    title: 'Pharmacist Profile',
                    subtitle: 'Manage clinic pharmacy formulary & session',
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.primary, Color(0xFF1E3A8A)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                          child: Text(
                            'P',
                            style: GoogleFonts.inter(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Pharmacist',
                                style: GoogleFonts.inter(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '+91 77777 77777 · ${clinicInfo.receptionPhone}',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: Colors.white.withValues(alpha: 0.85),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                clinicInfo.clinicEmail,
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  color: Colors.white.withValues(alpha: 0.78),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  RxMobileKpiStrip(
                    stats: [
                      RxKpiStat(
                        label: 'Total Drugs',
                        value: '${meds.length}',
                        accentColor: RxTokens.primaryBlue,
                        icon: Icons.medication_rounded,
                      ),
                      RxKpiStat(
                        label: 'Low Stock',
                        value: '$lowCount',
                        accentColor: const Color(0xFFD97706),
                        icon: Icons.warning_amber_rounded,
                      ),
                      RxKpiStat(
                        label: 'Out of Stock',
                        value: '$outCount',
                        accentColor: const Color(0xFFDC2626),
                        icon: Icons.error_outline_rounded,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: Color(0xFFFECACA)),
                      backgroundColor: const Color(0xFFFEF2F2),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.logout_rounded),
                    label: Text(
                      'Sign Out',
                      style: GoogleFonts.inter(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () async {
                      await ref.read(sessionProvider.notifier).signOut();
                      if (context.mounted) {
                        context.go('/');
                      }
                    },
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
