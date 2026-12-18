import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/clinic_info_config.dart';
import '../../../core/providers/clinic_live_config_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/app_logo.dart';

/// Help & Support screen showing Clinic Email, WhatsApp, Reception Desk Numbers,
/// Operating Timings, and direct communication channels backed in real time by Firebase.
class HelpSupportScreen extends ConsumerWidget {
  const HelpSupportScreen({super.key});

  Future<void> _launchCall(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri.parse('tel:$clean');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _launchEmail(String email) async {
    final uri = Uri.parse(
      'mailto:$email?subject=Assistance%20Request%20-%20ILAR%20Clinic',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _launchWhatsApp(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final uri = Uri.parse(
      'https://wa.me/$clean?text=Hello%20ILAR%20Clinic%2C%20I%20need%20assistance',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info =
        ref.watch(clinicInfoStreamProvider).valueOrNull ??
        const ClinicInfoConfig();

    return Scaffold(
      backgroundColor: context.canvasBg,
      appBar: AppBar(
        backgroundColor: context.canvasBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: context.textPrimary,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Need Help?',
          style: AppTextStyles.titleMedium.copyWith(color: context.textPrimary),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Column(
          children: [
            const SizedBox(height: 10),
            const AppLogo(size: 64),
            const SizedBox(height: 14),
            Text(
              'We are here to assist you',
              style: GoogleFonts.inter(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              info.supportNote,
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textMuted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),

            // ── Direct Action Grid ──────────────────────────────────────────
            Row(
              children: [
                if (info.showCallDesk) ...[
                  Expanded(
                    child: _buildActionTile(
                      icon: Icons.phone_in_talk_rounded,
                      title: 'Call Desk',
                      subtitle: 'Direct help',
                      color: const Color(0xFF034DA2),
                      onTap: () => _launchCall(info.receptionPhone),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: _buildActionTile(
                    icon: Icons.mail_outline_rounded,
                    title: 'Email Us',
                    subtitle: 'Online inquiry',
                    color: const Color(0xFF10B981),
                    onTap: () => _launchEmail(info.clinicEmail),
                  ),
                ),
                if (info.showWhatsappSupport) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildActionTile(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'WhatsApp',
                      subtitle: 'Instant chat',
                      color: const Color(0xFF25D366),
                      onTap: () => _launchWhatsApp(info.whatsappPhone),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 20),

            // ── Contact Details Card ────────────────────────────────────────
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.borderColor),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Clinic Reception & Support',
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildContactRow(
                    icon: Icons.phone_outlined,
                    label: 'Call Desk',
                    value: info.receptionPhone,
                    onTap: () => _launchCall(info.receptionPhone),
                  ),
                  if (info.showWhatsappSupport) ...[
                    Divider(height: 24, color: context.dividerColor),
                    _buildContactRow(
                      icon: Icons.chat_outlined,
                      label: 'WhatsApp Support',
                      value: info.whatsappPhone,
                      onTap: () => _launchWhatsApp(info.whatsappPhone),
                    ),
                  ],
                  Divider(height: 24, color: context.dividerColor),
                  _buildContactRow(
                    icon: Icons.alternate_email_rounded,
                    label: 'Official Email',
                    value: info.clinicEmail,
                    onTap: () => _launchEmail(info.clinicEmail),
                  ),
                  Divider(height: 24, color: context.dividerColor),
                  _buildContactRow(
                    icon: Icons.access_time_rounded,
                    label: 'Desk Operating Hours',
                    value: info.timings,
                    onTap: null,
                  ),
                  Divider(height: 24, color: context.dividerColor),
                  _buildContactRow(
                    icon: Icons.location_on_outlined,
                    label: 'Clinic Address',
                    value: info.address,
                    onTap: null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.2)),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: GoogleFonts.inter(
                fontSize: 11,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContactRow({
    required IconData icon,
    required String label,
    required String value,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: AppColors.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: onTap != null
                          ? AppColors.primary
                          : AppColors.textDark,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            if (onTap != null)
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 13,
                color: AppColors.textMuted,
              ),
          ],
        ),
      ),
    );
  }
}
