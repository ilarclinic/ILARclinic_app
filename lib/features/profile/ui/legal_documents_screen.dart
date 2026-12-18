import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/models/clinic_info_config.dart';
import '../../../core/providers/clinic_live_config_provider.dart';
import '../../../core/providers/session_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Google Play Store–compliant Legal & Privacy Center for ILAR Clinic.
/// Tabs:
/// - 0: Privacy Policy
/// - 1: Data Usage & Safety
/// - 2: Terms & Conditions
class LegalDocumentsScreen extends ConsumerStatefulWidget {
  final int initialTab;

  const LegalDocumentsScreen({
    super.key,
    this.initialTab = 0,
  });

  @override
  ConsumerState<LegalDocumentsScreen> createState() =>
      _LegalDocumentsScreenState();
}

class _LegalDocumentsScreenState extends ConsumerState<LegalDocumentsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    final safeIndex = widget.initialTab.clamp(0, 2);
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: safeIndex,
    );
  }

  @override
  void didUpdateWidget(covariant LegalDocumentsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab) {
      _tabController.animateTo(widget.initialTab.clamp(0, 2));
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final legal = ref.watch(legalDocumentsStreamProvider).valueOrNull ??
        const LegalDocumentsConfig();
    final clinicInfo = ref.watch(clinicInfoStreamProvider).valueOrNull ??
        const ClinicInfoConfig();

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: AppColors.textDark,
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              context.go('/');
            }
          },
        ),
        title: Text(
          'Legal, Privacy & Data Usage',
          style: AppTextStyles.titleMedium,
        ),
        centerTitle: true,
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textMuted,
          indicatorColor: AppColors.primary,
          indicatorWeight: 2.5,
          labelStyle: GoogleFonts.inter(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: GoogleFonts.inter(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
          ),
          tabs: const [
            Tab(text: 'Privacy Policy'),
            Tab(text: 'Data Usage'),
            Tab(text: 'Terms'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildPrivacyPolicyTab(
            context,
            session.isAuthenticated,
            legal,
            clinicInfo,
          ),
          _buildDataUsageTab(
            context,
            session.isAuthenticated,
            legal,
            clinicInfo,
          ),
          _buildTermsTab(context, legal, clinicInfo),
        ],
      ),
    );
  }

  Widget _buildGuaranteeBanner(LegalDocumentsConfig legal) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF034DA2), Color(0xFF0B254E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.verified_user_rounded,
                color: Color(0xFF93C5FD),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  legal.guaranteeTitle,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            legal.guaranteeBody,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              height: 1.45,
              color: const Color(0xFFE2E8F0),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrivacyPolicyTab(
    BuildContext context,
    bool isAuthenticated,
    LegalDocumentsConfig legal,
    ClinicInfoConfig clinicInfo,
  ) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _buildGuaranteeBanner(legal),
        const SizedBox(height: 16),
        _buildMetaChip('Effective / Updated: ${legal.lastUpdated} · ILAR Clinic'),
        const SizedBox(height: 12),
        ...legal.privacySections.map(
          (sec) => _buildSectionCard(title: sec.title, body: sec.body),
        ),
        if (isAuthenticated) _buildDeleteAccountShortcut(context),
        _buildClinicContactCard(clinicInfo),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildDataUsageTab(
    BuildContext context,
    bool isAuthenticated,
    LegalDocumentsConfig legal,
    ClinicInfoConfig clinicInfo,
  ) {
    const tilePalette = [
      (Icons.cloud_done_outlined, Color(0xFF034DA2)),
      (Icons.medical_services_outlined, Color(0xFF059669)),
      (Icons.block_rounded, Color(0xFFDC2626)),
      (Icons.sms_outlined, Color(0xFF7C3AED)),
      (Icons.notifications_active_outlined, Color(0xFFD97706)),
    ];

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _buildGuaranteeBanner(legal),
        const SizedBox(height: 16),
        for (int i = 0; i < legal.dataUsageSections.length; i++)
          _buildDataUsageTile(
            icon: tilePalette[i % tilePalette.length].$1,
            iconColor: tilePalette[i % tilePalette.length].$2,
            title: legal.dataUsageSections[i].title,
            subtitle: legal.dataUsageSections[i].body,
          ),
        if (isAuthenticated) _buildDeleteAccountShortcut(context),
        _buildClinicContactCard(clinicInfo),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildTermsTab(
    BuildContext context,
    LegalDocumentsConfig legal,
    ClinicInfoConfig clinicInfo,
  ) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _buildMetaChip('Effective / Updated: ${legal.lastUpdated} · ILAR Clinic'),
        const SizedBox(height: 12),
        ...legal.termsSections.map(
          (sec) => _buildSectionCard(title: sec.title, body: sec.body),
        ),
        _buildClinicContactCard(clinicInfo),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildMetaChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: AppColors.primary,
        ),
      ),
    );
  }

  Widget _buildSectionCard({required String title, required String body}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: GoogleFonts.inter(
              fontSize: 13,
              height: 1.5,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDataUsageTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    height: 1.45,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeleteAccountShortcut(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.error,
          side: const BorderSide(color: Color(0xFFFECACA)),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: const Icon(Icons.delete_outline_rounded, size: 18),
        label: Text(
          'Manage or Delete My Account & Portal Data',
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        onPressed: () => context.push('/profile/delete-account'),
      ),
    );
  }

  Widget _buildClinicContactCard(ClinicInfoConfig clinicInfo) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Clinic & Privacy Contact',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'ILAR Clinic · Reg. No. CHEN ALL 2020018492\n${clinicInfo.address}\nPhone: ${clinicInfo.receptionPhone} · Email: ${clinicInfo.clinicEmail}',
            style: GoogleFonts.inter(
              fontSize: 12,
              height: 1.45,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
