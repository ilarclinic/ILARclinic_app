import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/models/appointment_model.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/providers/appointments_provider.dart';
import '../../../core/providers/language_provider.dart';
import '../../../core/providers/session_provider.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../auth/controllers/create_profile_controller.dart';
import '../../backend/auth_service.dart';

/// Patient Profile screen with header card, clinical preferences, and account options.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreLanguageFromFirestore());
  }

  Future<void> _restoreLanguageFromFirestore() async {
    final session = ref.read(sessionProvider);
    if (session.phone.isNotEmpty) {
      final profile = await AuthService().getUserProfileByPhone(session.phone);
      final savedLang = (profile?['preferredLanguage'] ?? profile?['language']) as String?;
      if (savedLang != null && savedLang.isNotEmpty && mounted) {
        ref.read(languageProvider.notifier).setLanguageByCode(savedLang);
      }
    }
  }

  void _showLanguageSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final l10n = ref.watch(appLocalizationsProvider);
          final currentLang = ref.watch(languageProvider);
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.75,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(l10n.preferredLanguage, style: AppTextStyles.titleMedium),
                    const SizedBox(height: 6),
                    Text(
                      l10n.languageSubtitle,
                      style: AppTextStyles.caption.copyWith(color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 14),
                    for (final lang in supportedLanguages)
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        decoration: BoxDecoration(
                          color: currentLang.code == lang.code
                              ? const Color(0xFFEFF6FF)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: currentLang.code == lang.code
                                ? const Color(0xFF93C5FD)
                                : Colors.grey.shade200,
                          ),
                        ),
                        child: ListTile(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          title: Text(
                            lang.name,
                            style: AppTextStyles.body.copyWith(
                              fontWeight: currentLang.code == lang.code
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: currentLang.code == lang.code
                                  ? const Color(0xFF1D4ED8)
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                          subtitle: Text(
                            lang.nativeName,
                            style: TextStyle(
                              fontSize: 12,
                              color: currentLang.code == lang.code
                                  ? const Color(0xFF2563EB)
                                  : const Color(0xFF64748B),
                            ),
                          ),
                          trailing: currentLang.code == lang.code
                              ? const Icon(Icons.check_circle_rounded, color: AppColors.primary)
                              : const Icon(Icons.circle_outlined, color: AppColors.cardBorder),
                          onTap: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            ref.read(languageProvider.notifier).setLanguage(lang);
                            setSheetState(() {});
                            Navigator.of(ctx).pop();

                            final session = ref.read(sessionProvider);
                            if (session.phone.isNotEmpty) {
                              await AuthService().updateUserPreferredLanguage(
                                phone: session.phone,
                                languageCode: lang.code,
                                languageName: lang.name,
                              );
                            }

                            if (!mounted) return;
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  '${l10n.preferredLanguage}: ${lang.displayName}',
                                ),
                                backgroundColor: const Color(0xFF034DA2),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showTermsDialog(String title, String content) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: AppTextStyles.titleMedium),
        content: SingleChildScrollView(
          child: Text(content, style: AppTextStyles.body),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showLogoutDialog() {

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Log out of ILAR Clinic?', style: AppTextStyles.titleMedium),
        content: const Text(
          'You will need to verify your phone number with an OTP to sign in again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel', style: AppTextStyles.muted),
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
              context.go('/');
            },
            child: const Text('Log Out', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final session = ref.watch(sessionProvider);
    final l10n = ref.watch(appLocalizationsProvider);
    final allApts = ref.watch(appointmentsProvider);
    final cleanUserPhone = session.phone.replaceAll(RegExp(r'\D'), '');
    final cancelledApts = allApts.where((a) {
      if (a.status != AppointmentStatus.cancelled) return false;
      final cleanPtPhone = a.patientPhone.replaceAll(RegExp(r'\D'), '');
      if (cleanUserPhone.isNotEmpty && cleanPtPhone.isNotEmpty) {
        if (cleanUserPhone.length >= 10 && cleanPtPhone.length >= 10) {
          return cleanUserPhone.substring(cleanUserPhone.length - 10) ==
              cleanPtPhone.substring(cleanPtPhone.length - 10);
        }
        return cleanUserPhone == cleanPtPhone;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            final session = ref.read(sessionProvider);
            final currentUser = ref.read(userProvider);
            if (session.phone.isNotEmpty) {
              final profile = await AuthService().getUserProfileByPhone(session.phone);
              if (profile != null) {
                final dobStr = profile['dob'] as String?;
                final dob = dobStr != null
                    ? DateTime.tryParse(dobStr) ?? DateTime(2000, 1, 1)
                    : DateTime(2000, 1, 1);
                ref.read(userProvider.notifier).updateFromAuth(
                      fullName: (profile['fullName'] ?? profile['name'] ?? '') as String,
                      dob: dob,
                      gender: (profile['gender'] as String?) ?? 'Other',
                      email: profile['email'] as String?,
                      isFamilyMember: profile['isFamilyMember'] as bool? ?? false,
                      guardianName: profile['guardianName'] as String?,
                      relationship: profile['relationship'] as String?,
                    );
                final savedLang = (profile['preferredLanguage'] ?? profile['language']) as String?;
                if (savedLang != null && savedLang.isNotEmpty) {
                  ref.read(languageProvider.notifier).setLanguageByCode(savedLang);
                }
              } else if (currentUser.fullName.trim().isNotEmpty) {
                // If local user data exists but is missing in Firestore, sync to Firestore
                await AuthService().savePatientProfile(
                  data: ProfileData(
                    fullName: currentUser.fullName,
                    dob: currentUser.dob,
                    gender: currentUser.gender.isNotEmpty ? currentUser.gender : 'Other',
                    email: currentUser.email,
                    isFamilyMember: currentUser.isFamilyMember,
                    guardianName: currentUser.guardianName,
                    relationship: currentUser.relationship,
                  ),
                  phone: session.phone,
                );
              }
            }
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
            children: [
              const SizedBox(height: 16),

              // ── Header Card (Gradient with User Info) ─────────────────────
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primary, Color(0xFF1E3A8A)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.28),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        user.initials,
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
                            user.fullName,
                            style: GoogleFonts.inter(
                              fontSize: 17.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${user.age} yrs · ${user.gender} · Blood: ${user.bloodGroup}',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.8),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user.phone,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.75),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, color: Colors.white),
                      onPressed: () => context.push('/profile/edit'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // ── Cancelled Appointments Section ─────────────────────────────
              if (cancelledApts.isNotEmpty) ...[
                _buildCancelledAppointmentsSection(cancelledApts),
                const SizedBox(height: 14),
              ],

              // ── Preferences Group ─────────────────────────────────────────
              _buildSectionCard(
                title: l10n.preferences,
                children: [
                  _buildListTile(
                    icon: Icons.language_rounded,
                    title: l10n.preferredLanguage,
                    trailingText: ref.watch(languageProvider).displayName,
                    onTap: _showLanguageSheet,
                  ),
                  Divider(height: 1, color: AppColors.divider),
                  _buildListTile(
                    icon: Icons.notifications_none_rounded,
                    title: l10n.notifications,
                    onTap: () => context.push('/profile/notifications'),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // ── Clinic & Care Group ───────────────────────────────────────
              _buildSectionCard(
                title: 'Clinic & Care',
                children: [
                  _buildListTile(
                    icon: Icons.local_hospital_outlined,
                    title: 'About ILAR Clinic',
                    onTap: () => context.push('/profile/about'),
                  ),
                  Divider(height: 1, color: AppColors.divider),
                  _buildListTile(
                    icon: Icons.support_agent_rounded,
                    title: 'Need Help?',
                    onTap: () => context.push('/profile/help'),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // ── Legal & Policy Group ──────────────────────────────────────
              _buildSectionCard(
                title: 'Legal & Compliance',
                children: [
                  _buildListTile(
                    icon: Icons.description_outlined,
                    title: 'Terms of Use',
                    onTap: () => _showTermsDialog(
                      'Terms of Use',
                      'ILAR Clinic app facilitates appointment bookings and access to patient clinical records. In-person emergency consultations should be directed to the nearest casualty emergency ward.',
                    ),
                  ),
                  Divider(height: 1, color: AppColors.divider),
                  _buildListTile(
                    icon: Icons.privacy_tip_outlined,
                    title: 'Privacy Policy',
                    onTap: () => _showTermsDialog(
                      'Privacy Policy',
                      'Your clinical records, prescriptions, and health details are encrypted and treated with strict medical confidentiality in accordance with medical ethics and data privacy norms.',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // ── Account Actions ───────────────────────────────────────────
              _buildSectionCard(
                title: 'Account',
                children: [
                  _buildListTile(
                    icon: Icons.logout_rounded,
                    title: l10n.logout,
                    textColor: AppColors.error,
                    iconColor: AppColors.error,
                    onTap: _showLogoutDialog,
                  ),
                  Divider(height: 1, color: AppColors.divider),
                  _buildListTile(
                    icon: Icons.delete_outline_rounded,
                    title: 'Delete Account',
                    textColor: AppColors.error,
                    iconColor: AppColors.error,
                    onTap: () => context.push('/profile/delete-account'),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── App Version ───────────────────────────────────────────────
              Text(
                'ILAR Clinic Patient App · Version 0.1.0',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textMuted,
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 110),
            ],
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildCancelledAppointmentsSection(List<Appointment> cancelledApts) {
    final l10n = ref.watch(appLocalizationsProvider);
    return _buildSectionCard(
      title: '${l10n.cancelledAppointments} (${cancelledApts.length})',
      children: [
        for (int i = 0; i < cancelledApts.take(3).length; i++) ...[
          if (i > 0) Divider(height: 1, color: AppColors.divider),
          _buildCancelledAppointmentTile(cancelledApts[i]),
        ],
        if (cancelledApts.length > 3) ...[
          Divider(height: 1, color: AppColors.divider),
          Material(
            color: Colors.transparent,
            child: ListTile(
              dense: true,
              title: Text(
                'View all ${cancelledApts.length} cancelled appointments in Appointments →',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
              onTap: () => context.go('/appointments'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCancelledAppointmentTile(Appointment apt) {
    final dateStr = DateFormat('EEE, d MMM yyyy · h:mm a').format(apt.dateTime);
    final reason = apt.cancelReason ?? '';

    return Material(
      color: Colors.transparent,
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        onTap: () => context.push('/appointments/${apt.id}'),
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFFECACA)),
          ),
          child: const Icon(
            Icons.event_busy_rounded,
            color: Color(0xFFDC2626),
            size: 18,
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                apt.doctor.name,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Text(
                'CANCELLED',
                style: GoogleFonts.inter(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFFDC2626),
                ),
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 3),
            Text(
              '${apt.bookingRef} · $dateStr',
              style: GoogleFonts.inter(
                fontSize: 11.5,
                color: const Color(0xFF64748B),
              ),
            ),
            if (reason.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                'Reason: $reason',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: const Color(0xFF991B1B),
                  fontStyle: FontStyle.italic,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          size: 18,
          color: Color(0xFF94A3B8),
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 16, top: 14, bottom: 6),
              child: Text(
                title.toUpperCase(),
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textMuted,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildListTile({
    required IconData icon,
    required String title,
    String? trailingText,
    Color? textColor,
    Color? iconColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: ListTile(
        dense: true,
        onTap: onTap,
        leading: Icon(
          icon,
          size: 20,
          color: iconColor ?? AppColors.primary,
        ),
        title: Text(
          title,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: textColor ?? AppColors.textDark,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (trailingText != null) ...[
              Text(
                trailingText,
                style: AppTextStyles.caption.copyWith(
                  fontSize: 12.5,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(width: 4),
            ],
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
