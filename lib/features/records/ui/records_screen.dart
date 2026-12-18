import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/models/record_model.dart';
import '../../../core/providers/language_provider.dart';
import '../../../core/providers/records_provider.dart';
import '../../../core/providers/session_provider.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/services/bill_pdf_service.dart';
import '../../../core/services/prescription_pdf_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../receptionist/data/models/bill_rx.dart';
import '../../../receptionist/ui/shared/rx_formatters.dart';
import '../../../shared/widgets/initials_avatar.dart';
import 'prescription_viewer_screen.dart';

/// Records screen displaying digital prescriptions and shared bills for the patient.
class RecordsScreen extends ConsumerStatefulWidget {
  final int initialTabIndex;
  final bool triggerUploadShake;

  const RecordsScreen({
    super.key,
    this.initialTabIndex = 0,
    this.triggerUploadShake = false,
  });

  @override
  ConsumerState<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends ConsumerState<RecordsScreen> {
  late int _selectedTab;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTabIndex == 1 ? 1 : 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final session = ref.read(sessionProvider);
        if (session.phone.isNotEmpty) {
          final user = ref.read(userProvider);
          ref
              .read(prescriptionsProvider.notifier)
              .loadForPatient(session.phone, patientName: user.fullName);
        }
      }
    });
  }

  @override
  void didUpdateWidget(covariant RecordsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabIndex != oldWidget.initialTabIndex) {
      setState(() {
        _selectedTab = widget.initialTabIndex == 1 ? 1 : 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ref.watch(appLocalizationsProvider);
    final langCode = ref.watch(languageProvider).code;
    final prescriptions = ref.watch(prescriptionsProvider);
    final bills = ref.watch(patientBillsProvider);

    return Scaffold(
      backgroundColor: context.isDarkMode ? context.canvasBg : AppColors.surface,
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),

              // ── Header Row ────────────────────────────────────────────────
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _selectedTab == 0 ? l10n.prescriptionsTab : l10n.billsTab,
                    style: GoogleFonts.inter(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimary,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _selectedTab == 0
                        ? l10n.recordsSubtitle
                        : l10n.billsAppearHint,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 13,
                      color: context.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // ── Segmented Tab Switcher (Prescriptions | Bills) ────────────
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: context.isDarkMode
                      ? context.cardBg
                      : const Color(0xFFEFF4FA),
                  borderRadius: BorderRadius.circular(14),
                  border: context.isDarkMode
                      ? Border.all(color: context.borderColor)
                      : null,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _TabButton(
                        label: l10n.prescriptionsTab,
                        count: prescriptions.length,
                        isSelected: _selectedTab == 0,
                        onTap: () => setState(() => _selectedTab = 0),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _TabButton(
                        label: l10n.billsTab,
                        count: bills.length,
                        isSelected: _selectedTab == 1,
                        onTap: () => setState(() => _selectedTab = 1),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // ── Tab Body ──────────────────────────────────────────────────
              Expanded(
                child: _selectedTab == 0
                    ? RefreshIndicator(
                        color: AppColors.primary,
                        onRefresh: () async {
                          final session = ref.read(sessionProvider);
                          final user = ref.read(userProvider);
                          await ref
                              .read(prescriptionsProvider.notifier)
                              .loadForPatient(
                                session.phone,
                                patientName: user.fullName,
                              );
                        },
                        child: _buildPrescriptionsList(
                          prescriptions,
                          l10n,
                          langCode,
                        ),
                      )
                    : _buildBillsList(bills, l10n),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPrescriptionsList(
    List<Prescription> list,
    AppLocalizations l10n,
    String langCode,
  ) {
    if (list.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.description_outlined,
                size: 48,
                color: AppColors.textMuted.withValues(alpha: 0.35),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.noPrescriptionsYet,
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.prescriptionsAppearHint,
                textAlign: TextAlign.center,
                style: AppTextStyles.caption.copyWith(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 80),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 110, top: 4),
      itemCount: list.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final rx = list[index];
        return _PrescriptionCard(
          prescription: rx,
          sharePdfLabel: l10n.shareAsPdf,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PrescriptionViewerScreen(prescription: rx),
              ),
            );
          },
          onSharePdf: rx.rawRx != null
              ? () => PrescriptionPdfService.sharePrescriptionPdf(
                    rx: rx.rawRx!,
                    languageCode: langCode,
                  )
              : null,
        );
      },
    );
  }

  Widget _buildBillsList(List<BillRx> bills, AppLocalizations l10n) {
    if (bills.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.receipt_long_outlined,
                size: 48,
                color: AppColors.textMuted.withValues(alpha: 0.35),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.noBillsYet,
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.billsAppearHint,
                textAlign: TextAlign.center,
                style: AppTextStyles.caption.copyWith(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 80),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 110, top: 4),
      itemCount: bills.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final bill = bills[index];
        return _PatientBillCard(
          bill: bill,
          l10n: l10n,
          onTap: () => _showBillDetailSheet(context, bill, l10n),
          onSharePdf: () => BillPdfService.shareBillPdf(bill: bill),
        );
      },
    );
  }

  void _showBillDetailSheet(
    BuildContext context,
    BillRx bill,
    AppLocalizations l10n,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 18,
          bottom: MediaQuery.of(ctx).padding.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  bill.id,
                  style: GoogleFonts.inter(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
            Text(
              '${bill.date} · ${bill.doctorName}',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 12),
            ...bill.items.map(
              (item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          color: AppColors.textDark,
                        ),
                      ),
                    ),
                    Text(
                      RxFormatters.formatCurrency(item.amount),
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total',
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
                Text(
                  RxFormatters.formatCurrency(bill.totalAmount),
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: Text(
                  l10n.shareAsPdf,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: () => BillPdfService.shareBillPdf(bill: bill),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  final String label;
  final int count;
  final bool isSelected;
  final VoidCallback onTap;

  const _TabButton({
    required this.label,
    required this.count,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? context.primaryButtonBg : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? Colors.white : context.textMuted,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.22)
                    : context.primaryAccent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$count',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? Colors.white : context.primaryAccent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrescriptionCard extends StatelessWidget {
  final Prescription prescription;
  final String sharePdfLabel;
  final VoidCallback onTap;
  final VoidCallback? onSharePdf;

  const _PrescriptionCard({
    required this.prescription,
    required this.sharePdfLabel,
    required this.onTap,
    this.onSharePdf,
  });

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat('dd MMM yyyy').format(prescription.issuedAt);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0B254E),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF1E3A6D)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25),
                          width: 1.5,
                        ),
                      ),
                      child: ClipOval(
                        child: prescription.doctorPhotoAsset != null
                            ? Image.asset(
                                prescription.doctorPhotoAsset!,
                                fit: BoxFit.cover,
                                alignment: Alignment.topCenter,
                                errorBuilder: (_, _, _) =>
                                    InitialsAvatar.forDoctor(
                                  prescription.doctorInitials ?? 'DR',
                                  size: 44,
                                ),
                              )
                            : InitialsAvatar.forDoctor(
                                prescription.doctorInitials ?? 'DR',
                                size: 44,
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            prescription.doctorName,
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            prescription.specialty,
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF93C5FD),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (onSharePdf != null)
                      IconButton(
                        tooltip: sharePdfLabel,
                        icon: const Icon(
                          Icons.picture_as_pdf_outlined,
                          color: Color(0xFF93C5FD),
                          size: 20,
                        ),
                        onPressed: onSharePdf,
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.12),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_rounded,
                          size: 14,
                          color: Color(0xFF93C5FD),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          dateStr,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Text(
                          'Ref: ${prescription.bookingRef ?? 'ICA1000'}',
                          style: GoogleFonts.firaCode(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF93C5FD),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 12,
                          color: Colors.white.withValues(alpha: 0.6),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PatientBillCard extends StatelessWidget {
  final BillRx bill;
  final AppLocalizations l10n;
  final VoidCallback onTap;
  final VoidCallback onSharePdf;

  const _PatientBillCard({
    required this.bill,
    required this.l10n,
    required this.onTap,
    required this.onSharePdf,
  });

  @override
  Widget build(BuildContext context) {
    final isPaid = bill.isPaid;
    final statusText = isPaid
        ? '${l10n.paid}${bill.paymentMethod != null ? ' · ${bill.paymentMethod!.name.toUpperCase()}' : ''}'
        : l10n.pending;

    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.borderColor),
        boxShadow: context.isDarkMode
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bill.id,
                            style: GoogleFonts.firaCode(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: context.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${bill.date} · ${bill.doctorName}',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: context.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isPaid
                            ? const Color(0xFFDCFCE7)
                            : const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        statusText,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isPaid
                              ? const Color(0xFF15803D)
                              : const Color(0xFFB45309),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Divider(height: 1, color: Color(0xFFF1F5F9)),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${bill.items.length} item(s)',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          RxFormatters.formatCurrency(bill.totalAmount),
                          style: GoogleFonts.inter(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: Color(0xFFBFDBFE)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(
                        Icons.picture_as_pdf_outlined,
                        size: 16,
                      ),
                      label: Text(
                        l10n.shareAsPdf,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: onSharePdf,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
