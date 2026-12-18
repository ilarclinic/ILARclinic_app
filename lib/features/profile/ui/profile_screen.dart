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
import '../../../core/providers/theme_provider.dart';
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
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _restoreLanguageFromFirestore(),
    );
  }

  Future<void> _restoreLanguageFromFirestore() async {
    final session = ref.read(sessionProvider);
    if (session.phone.isNotEmpty) {
      final profile = await AuthService().getUserProfileByPhone(session.phone);
      final savedLang =
          (profile?['preferredLanguage'] ?? profile?['language']) as String?;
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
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
                    Text(
                      l10n.preferredLanguage,
                      style: AppTextStyles.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.languageSubtitle,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textMuted,
                      ),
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
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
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
                              ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppColors.primary,
                                )
                              : const Icon(
                                  Icons.circle_outlined,
                                  color: AppColors.cardBorder,
                                ),
                          onTap: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            ref
                                .read(languageProvider.notifier)
                                .setLanguage(lang);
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

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Log out of ILAR Clinic?',
          style: AppTextStyles.titleMedium,
        ),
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
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(sessionProvider.notifier).signOut();
              ref.read(userProvider.notifier).reset();
              await AuthService().signOut();
              if (!mounted) return;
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
    }).toList()..sort((a, b) => b.dateTime.compareTo(a.dateTime));

    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;

    return Scaffold(
      backgroundColor: context.isDarkMode
          ? context.canvasBg
          : AppColors.surface,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: context.primaryAccent,
          onRefresh: () async {
            final session = ref.read(sessionProvider);
            final currentUser = ref.read(userProvider);
            if (session.phone.isNotEmpty) {
              final profile = await AuthService().getUserProfileByPhone(
                session.phone,
              );
              if (profile != null) {
                final dobStr = profile['dob'] as String?;
                final dob = dobStr != null
                    ? DateTime.tryParse(dobStr) ?? DateTime(2000, 1, 1)
                    : DateTime(2000, 1, 1);
                ref
                    .read(userProvider.notifier)
                    .updateFromAuth(
                      fullName:
                          (profile['fullName'] ?? profile['name'] ?? '')
                              as String,
                      dob: dob,
                      gender: (profile['gender'] as String?) ?? 'Other',
                      email: profile['email'] as String?,
                      isFamilyMember:
                          profile['isFamilyMember'] as bool? ?? false,
                      guardianName: profile['guardianName'] as String?,
                      relationship: profile['relationship'] as String?,
                    );
                final savedLang =
                    (profile['preferredLanguage'] ?? profile['language'])
                        as String?;
                if (savedLang != null && savedLang.isNotEmpty) {
                  ref
                      .read(languageProvider.notifier)
                      .setLanguageByCode(savedLang);
                }
              } else if (currentUser.fullName.trim().isNotEmpty) {
                // If local user data exists but is missing in Firestore, sync to Firestore
                await AuthService().savePatientProfile(
                  data: ProfileData(
                    fullName: currentUser.fullName,
                    dob: currentUser.dob,
                    gender: currentUser.gender.isNotEmpty
                        ? currentUser.gender
                        : 'Other',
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
          child: LayoutBuilder(
            builder: (context, constraints) {
              final horizontalPadding = constraints.maxWidth < 360
                  ? 14.0
                  : 20.0;
              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 12),

                    // ── Minimal Top Header ──────────────────────────────────
                    _buildTopBar(),
                    const SizedBox(height: 14),

                    // ── Hero Identity Card ──────────────────────────────────
                    _buildHeroCard(
                      user,
                      user.phone.trim().isNotEmpty ? user.phone : session.phone,
                    ),
                    const SizedBox(height: 20),

                    // ── Preferences Group ───────────────────────────────────
                    _buildSectionCard(
                      title: l10n.preferences,
                      children: [
                        _buildListTile(
                          icon: Icons.language_rounded,
                          iconColor: context.primaryAccent,
                          title: l10n.preferredLanguage,
                          trailingPill: ref.watch(languageProvider).displayName,
                          onTap: _showLanguageSheet,
                        ),
                        _buildIndentedDivider(),
                        _buildListTile(
                          icon: Icons.notifications_none_rounded,
                          iconColor: const Color(0xFF0284C7),
                          title: l10n.notifications,
                          onTap: () => context.push('/profile/notifications'),
                        ),
                        _buildIndentedDivider(),
                        _buildDarkModeTile(isDark),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // ── Clinic & Care Group ─────────────────────────────────
                    _buildSectionCard(
                      title: 'Clinic & Care',
                      children: [
                        _buildListTile(
                          icon: Icons.event_busy_outlined,
                          iconColor: const Color(0xFFDC2626),
                          title: 'Cancelled Bookings',
                          trailingPill: cancelledApts.isNotEmpty
                              ? '${cancelledApts.length}'
                              : null,
                          onTap: () =>
                              _showCancelledBookingsSheet(cancelledApts),
                        ),
                        _buildIndentedDivider(),
                        _buildListTile(
                          icon: Icons.local_hospital_outlined,
                          iconColor: const Color(0xFF0D9488),
                          title: 'About ILAR Clinic',
                          onTap: () => context.push('/profile/about'),
                        ),
                        _buildIndentedDivider(),
                        _buildListTile(
                          icon: Icons.support_agent_rounded,
                          iconColor: const Color(0xFF4F46E5),
                          title: 'Need Help?',
                          onTap: () => context.push('/profile/help'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // ── Legal & Policy Group ────────────────────────────────
                    _buildSectionCard(
                      title: 'Legal & Compliance',
                      children: [
                        _buildListTile(
                          icon: Icons.privacy_tip_outlined,
                          iconColor: const Color(0xFF475569),
                          title: l10n.privacyPolicy,
                          onTap: () => context.push('/legal/privacy'),
                        ),
                        _buildIndentedDivider(),
                        _buildListTile(
                          icon: Icons.verified_user_outlined,
                          iconColor: const Color(0xFF475569),
                          title: l10n.dataUsage,
                          onTap: () => context.push('/legal/data-usage'),
                        ),
                        _buildIndentedDivider(),
                        _buildListTile(
                          icon: Icons.description_outlined,
                          iconColor: const Color(0xFF475569),
                          title: l10n.termsAndConditions,
                          onTap: () => context.push('/legal/terms'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // ── Account Actions (Separated for Safety) ──────────────
                    _buildSectionCard(
                      title: 'Account',
                      children: [
                        _buildListTile(
                          icon: Icons.logout_rounded,
                          iconColor: const Color(0xFFD97706),
                          title: l10n.logout,
                          onTap: _showLogoutDialog,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildDangerActionCard(
                      icon: Icons.delete_outline_rounded,
                      title: 'Delete Account',
                      onTap: () => context.push('/profile/delete-account'),
                    ),
                    const SizedBox(height: 24),

                    // ── App Version ─────────────────────────────────────────
                    Column(
                      children: [
                        Text(
                          'ILAR Clinic Patient App',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            color: AppColors.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Version 0.1.0',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textMuted.withValues(alpha: 0.8),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 110),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  void _showCancelledBookingsSheet(List<Appointment> cancelledApts) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: cancelledApts.isEmpty ? 0.42 : 0.65,
          minChildSize: 0.35,
          maxChildSize: 0.9,
          expand: false,
          builder: (_, scrollController) {
            return Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.event_busy_outlined,
                        color: Color(0xFFDC2626),
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Cancelled Bookings (${cancelledApts.length})',
                          style: GoogleFonts.inter(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textDark,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: cancelledApts.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.event_available_outlined,
                                  size: 42,
                                  color: Colors.grey.shade400,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No cancelled bookings',
                                  style: GoogleFonts.inter(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textDark,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Any appointments cancelled by you or the clinic will appear here.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  label: const Text('Book Appointment'),
                                  onPressed: () {
                                    Navigator.of(ctx).pop();
                                    context.push('/book');
                                  },
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: cancelledApts.length,
                          separatorBuilder: (_, _) =>
                              Divider(height: 1, color: AppColors.divider),
                          itemBuilder: (_, index) =>
                              _buildCancelledAppointmentTile(
                                cancelledApts[index],
                              ),
                        ),
                ),
              ],
            );
          },
        );
      },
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

  Widget _buildTopBar() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            'Profile',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              color: context.textPrimary,
              letterSpacing: -0.4,
            ),
          ),
        ),
        IconButton(
          tooltip: 'Edit Profile',
          onPressed: () => context.push('/profile/edit'),
          style: IconButton.styleFrom(
            backgroundColor: context.cardBg,
            side: BorderSide(color: context.borderColor),
          ),
          icon: Icon(Icons.edit_outlined, size: 18, color: context.textPrimary),
        ),
      ],
    );
  }

  Widget _buildHeroCard(dynamic user, String displayPhone) {
    final hasBloodGroup = (user.bloodGroup as String).trim().isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF034DA2), Color(0xFF1D4ED8), Color(0xFF1E3A8A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF034DA2).withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: [
            Positioned(
              right: -24,
              top: -28,
              child: Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.07),
                ),
              ),
            ),
            Positioned(
              right: 28,
              bottom: -38,
              child: Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.05),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.45),
                            width: 1.5,
                          ),
                        ),
                        child: Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            user.initials,
                            style: GoogleFonts.inter(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.fullName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: -0.2,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(
                                  Icons.phone_outlined,
                                  size: 13,
                                  color: Colors.white.withValues(alpha: 0.78),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    displayPhone,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.white.withValues(
                                        alpha: 0.85,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => context.push('/profile/edit'),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.edit_outlined,
                                  color: Colors.white,
                                  size: 14,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'Edit',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildHeroMetaChip(
                        icon: Icons.cake_outlined,
                        label: '${user.age} yrs',
                      ),
                      _buildHeroMetaChip(
                        icon: Icons.person_outline_rounded,
                        label: user.gender,
                      ),
                      if (hasBloodGroup)
                        _buildHeroMetaChip(
                          icon: Icons.bloodtype_outlined,
                          label: user.bloodGroup,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroMetaChip({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.9)),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIndentedDivider() {
    return Divider(
      height: 1,
      indent: 68,
      endIndent: 16,
      color: context.dividerColor,
    );
  }

  Widget _buildDarkModeTile(bool isDark) {
    final accent = isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      onTap: () => ref.read(themeModeProvider.notifier).toggleDarkMode(!isDark),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
          size: 19,
          color: accent,
        ),
      ),
      title: Text(
        'Dark Mode',
        style: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: context.textPrimary,
        ),
      ),
      subtitle: Text(
        isDark ? 'Deep clinical slate enabled' : 'Easier on eyes in low light',
        style: GoogleFonts.inter(fontSize: 11.5, color: context.textMuted),
      ),
      trailing: Switch.adaptive(
        value: isDark,
        activeTrackColor: context.primaryAccent,
        onChanged: (val) =>
            ref.read(themeModeProvider.notifier).toggleDarkMode(val),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: GoogleFonts.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: context.textMuted,
              letterSpacing: 0.8,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.borderColor),
            boxShadow: context.isDarkMode
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.025),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: Material(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildListTile({
    required IconData icon,
    required String title,
    String? trailingPill,
    Color? textColor,
    Color? iconColor,
    required VoidCallback onTap,
  }) {
    final effectiveIconColor = iconColor ?? context.primaryAccent;
    return Material(
      color: Colors.transparent,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
        onTap: onTap,
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: effectiveIconColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 19, color: effectiveIconColor),
        ),
        title: Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: textColor ?? context.textPrimary,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (trailingPill != null) ...[
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 110),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: context.primaryAccent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    trailingPill,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: context.primaryAccent,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: context.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDangerActionCard({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    final dangerBg = context.isDarkMode
        ? const Color(0xFF2D1518)
        : const Color(0xFFFEF2F2);
    final dangerBorder = context.isDarkMode
        ? const Color(0xFF7F1D1D)
        : const Color(0xFFFECACA);
    final dangerFg = context.errorFg;
    return Container(
      decoration: BoxDecoration(
        color: dangerBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: dangerBorder),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 2,
          ),
          onTap: onTap,
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: dangerFg.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 19, color: dangerFg),
          ),
          title: Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: dangerFg,
            ),
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: dangerFg.withValues(alpha: 0.7),
          ),
        ),
      ),
    );
  }
}
