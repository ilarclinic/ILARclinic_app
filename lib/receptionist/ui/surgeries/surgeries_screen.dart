import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/models/clinic_config_rx.dart';
import '../../data/models/patient_rx.dart';
import '../../data/models/sms_log_rx.dart';
import '../../data/models/surgery_rx.dart';
import '../../providers/receptionist_providers.dart';
import '../breakpoints.dart';
import '../shared/rx_formatters.dart';
import '../shared/rx_ui.dart';
import '../shared/sms_send_dialog.dart';
import 'surgeries_controller.dart';

class SurgeriesScreen extends ConsumerStatefulWidget {
  const SurgeriesScreen({super.key});

  @override
  ConsumerState<SurgeriesScreen> createState() => _SurgeriesScreenState();
}

class _SurgeriesScreenState extends ConsumerState<SurgeriesScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openAddSurgerySheet() {
    final isPhone = RxBreakpoints.isPhone(context);
    if (isPhone) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) => const _AddSurgeryEditor(),
      );
    } else {
      showDialog(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: Colors.white,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640, maxHeight: 760),
            child: const _AddSurgeryEditor(),
          ),
        ),
      );
    }
  }

  void _pickDateForSurgery(SurgeryRx surgery) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: surgery.surgeryDate ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );

    if (picked != null) {
      final ctrl = ref.read(surgeriesControllerProvider.notifier);
      final allSurgeries = ref.read(surgeriesStreamProvider).value ?? [];

      final hasConflict = ctrl.checkConflict(
        allSurgeries,
        surgery.doctorId,
        picked,
        surgery.location,
        excludeId: surgery.id,
      );

      if (hasConflict && mounted) {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706)),
                const SizedBox(width: 8),
                Text(
                  'Schedule Conflict',
                  style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w700, color: RxTokens.textDark),
                ),
              ],
            ),
            content: Text(
              'Dr. ${surgery.doctorName} already has another surgery scheduled at ${surgery.location} on ${RxFormatters.formatDateShort(picked)}. Proceed anyway?',
              style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textMuted),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text('Cancel', style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: RxTokens.textMuted)),
              ),
              RxPrimaryButton(
                label: 'Schedule Anyway',
                height: 40,
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
            ],
          ),
        );
        if (proceed != true) return;
      }

      await ctrl.scheduleDate(surgery.id, picked);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Surgery scheduled for ${RxFormatters.formatDateShort(picked)}')),
        );
      }
    }
  }

  void _sendSurgerySms(SurgeryRx surgery) {
    if (surgery.surgeryDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please schedule a date first')),
      );
      return;
    }

    final config = ref.read(clinicConfigStreamProvider).value ?? const ClinicConfig();
    final clinicPhone = config.clinicInfo.phone;
    final dateStr = RxFormatters.formatDateShort(surgery.surgeryDate!);

    final template =
        'ILAR Clinic: Your procedure with Dr. ${surgery.doctorName} is scheduled on $dateStr at ${surgery.location}. Call $clinicPhone for questions.';

    SmsSendDialog.show(
      context,
      recipients: [
        SmsRecipient(
          patientId: surgery.patientId,
          patientName: surgery.patientName,
          phone: surgery.phone,
          doctorName: surgery.doctorName,
          date: dateStr,
          location: surgery.location,
        ),
      ],
      kind: SmsKind.surgery,
      initialTemplate: template,
    );
  }

  void _cancelSurgery(SurgeryRx surgery) {
    final customCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Cancel Procedure?',
          style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w700, color: RxTokens.textDark),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Are you sure you want to cancel ${surgery.procedureName} for ${surgery.patientName}?',
              style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textMuted),
            ),
            const SizedBox(height: 14),
            Text('Reason:', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.textLabel)),
            const SizedBox(height: 6),
            RxInputContainer(
              child: TextField(
                controller: customCtrl,
                style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textDark),
                decoration: InputDecoration(
                  hintText: 'Enter reason (e.g. Patient postponed)...',
                  hintStyle: GoogleFonts.inter(fontSize: 14, color: RxTokens.textHint),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Back', style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: RxTokens.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              final nav = Navigator.of(ctx);
              final messenger = ScaffoldMessenger.of(context);
              await ref.read(surgeriesControllerProvider.notifier).cancel(
                    surgery.id,
                    customCtrl.text.isEmpty ? 'Cancelled by reception' : customCtrl.text,
                  );
              if (mounted) {
                nav.pop();
                messenger.showSnackBar(
                  const SnackBar(content: Text('Procedure marked as cancelled')),
                );
              }
            },
            child: Text('Cancel Procedure', style: GoogleFonts.inter(fontWeight: FontWeight.w700, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _makePhoneCall(String phone) async {
    final uri = Uri.parse('tel:$phone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(surgeriesControllerProvider);
    final allSurgeries = ref.watch(surgeriesStreamProvider).value ?? [];
    final config = ref.watch(clinicConfigStreamProvider).value ?? const ClinicConfig();
    final ctrl = ref.read(surgeriesControllerProvider.notifier);

    final filteredList = ctrl.filterSurgeries(allSurgeries);
    final needsDateCount = allSurgeries.where((s) => s.isAwaitingDate && s.status != SurgeryStatus.cancelled).length;
    final now = DateTime.now();
    final todayMidnight = DateTime(now.year, now.month, now.day);
    final upcomingCount = allSurgeries.where((s) => !s.isAwaitingDate && s.status == SurgeryStatus.scheduled && s.surgeryDate != null && !s.surgeryDate!.isBefore(todayMidnight)).length;
    final pastCount = allSurgeries.where((s) => s.status == SurgeryStatus.completed || s.status == SurgeryStatus.cancelled || (s.surgeryDate != null && s.surgeryDate!.isBefore(todayMidnight))).length;

    final isDesktop = RxBreakpoints.isDesktop(context);

    SurgeryRx? selectedSurgery;
    if (state.selectedSurgeryId != null) {
      selectedSurgery = filteredList.where((s) => s.id == state.selectedSurgeryId).firstOrNull;
    }
    selectedSurgery ??= filteredList.firstOrNull;

    return Container(
      color: RxTokens.canvasBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header & Filter Toolbar ───────────────────────────────────────
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop ? 36 : 16,
              vertical: isDesktop ? 24 : 16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RxPageHeader(
                  title: 'Surgeries',
                  subtitle: 'Schedule and monitor surgical procedures',
                  trailing: isDesktop
                      ? RxPrimaryButton(
                          label: 'Schedule Procedure',
                          icon: Icons.add_rounded,
                          height: 42,
                          onPressed: _openAddSurgerySheet,
                        )
                      : IconButton(
                          style: IconButton.styleFrom(
                            backgroundColor: RxTokens.primaryBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.all(10),
                          ),
                          icon: const Icon(Icons.add_rounded, size: 22),
                          tooltip: 'Schedule Procedure',
                          onPressed: _openAddSurgerySheet,
                        ),
                ),
                const SizedBox(height: 18),

                // Segmented Tabs track
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: RxTokens.inputFill,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildTabItem(
                        label: 'Needs Date ($needsDateCount)',
                        isSelected: state.currentTab == SurgeryTab.needsDate,
                        hasAlert: needsDateCount > 0,
                        onTap: () => ctrl.setTab(SurgeryTab.needsDate),
                      ),
                      const SizedBox(width: 4),
                      _buildTabItem(
                        label: 'Upcoming ($upcomingCount)',
                        isSelected: state.currentTab == SurgeryTab.upcoming,
                        onTap: () => ctrl.setTab(SurgeryTab.upcoming),
                      ),
                      const SizedBox(width: 4),
                      _buildTabItem(
                        label: 'Past ($pastCount)',
                        isSelected: state.currentTab == SurgeryTab.past,
                        onTap: () => ctrl.setTab(SurgeryTab.past),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Search & Doctor Row
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 650;

                    final doctorDropdown = RxInputContainer(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                      child: DropdownButtonFormField<String?>(
                        initialValue: state.selectedDoctorId,
                        isExpanded: true,
                        icon: const Icon(Icons.keyboard_arrow_down_rounded, color: RxTokens.textMuted),
                        style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textDark),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 10),
                        ),
                        items: [
                          const DropdownMenuItem(value: null, child: Text('All Surgeons')),
                          ...config.doctors.map((d) => DropdownMenuItem(value: d.id, child: Text(d.name))),
                        ],
                        onChanged: (v) => ctrl.setDoctor(v),
                      ),
                    );

                    final searchField = RxInputContainer(
                      child: Row(
                        children: [
                          const Icon(Icons.search_rounded, size: 20, color: RxTokens.textHint),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textDark),
                              decoration: InputDecoration(
                                hintText: 'Search procedure, patient or location...',
                                hintStyle: GoogleFonts.inter(fontSize: 14, color: RxTokens.textHint),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              onChanged: (v) => ctrl.setSearchQuery(v),
                            ),
                          ),
                          if (state.searchQuery.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18, color: RxTokens.textMuted),
                              onPressed: () {
                                _searchCtrl.clear();
                                ctrl.setSearchQuery('');
                              },
                            ),
                        ],
                      ),
                    );

                    if (isNarrow) {
                      return Column(
                        children: [
                          searchField,
                          const SizedBox(height: 10),
                          doctorDropdown,
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(flex: 3, child: searchField),
                        const SizedBox(width: 12),
                        Expanded(flex: 2, child: doctorDropdown),
                        if (!isDesktop) ...[
                          const SizedBox(width: 12),
                          RxPrimaryButton(
                            label: 'Add',
                            icon: Icons.add_rounded,
                            height: 42,
                            onPressed: _openAddSurgerySheet,
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),

          // ── Content Area ──────────────────────────────────────────────────
          Expanded(
            child: filteredList.isEmpty
                ? _buildEmptyState()
                : (isDesktop
                    ? _buildTwoPaneLayout(filteredList, selectedSurgery)
                    : _buildSingleListLayout(filteredList)),
          ),
        ],
      ),
    );
  }

  Widget _buildTabItem({
    required String label,
    required bool isSelected,
    bool hasAlert = false,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? RxTokens.primaryBlue : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? Colors.white : RxTokens.textMuted,
              ),
            ),
            if (hasAlert && !isSelected) ...[
              const SizedBox(width: 6),
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Color(0xFFDC2626),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: RxTokens.inputFill,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.medical_services_outlined, size: 48, color: RxTokens.textMuted),
          ),
          const SizedBox(height: 16),
          Text(
            'No surgeries in this view',
            style: GoogleFonts.inter(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: RxTokens.textDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Procedures scheduled by doctors or desk will appear here.',
            style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textMuted),
          ),
          const SizedBox(height: 20),
          RxPrimaryButton(
            label: 'Schedule Procedure Now',
            icon: Icons.add_rounded,
            onPressed: _openAddSurgerySheet,
          ),
        ],
      ),
    );
  }

  Widget _buildSingleListLayout(List<SurgeryRx> surgeries) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: surgeries.length,
      itemBuilder: (context, idx) {
        final s = surgeries[idx];
        return _ModernSurgeryCard(
          surgery: s,
          isSelected: false,
          onTap: () => _showSurgeryDetailBottomSheet(context, s),
          onPickDate: () => _pickDateForSurgery(s),
          onMarkCompleted: () => ref.read(surgeriesControllerProvider.notifier).markCompleted(s.id),
          onCancel: () => _cancelSurgery(s),
          onSendSms: () => _sendSurgerySms(s),
        );
      },
    );
  }

  void _showSurgeryDetailBottomSheet(BuildContext context, SurgeryRx surgery) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        expand: false,
        builder: (ctx, scrollCtrl) => SingleChildScrollView(
          controller: scrollCtrl,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: _ModernSurgeryDetailPanel(
              surgery: surgery,
              onCall: () => _makePhoneCall(surgery.phone),
              onPickDate: () => _pickDateForSurgery(surgery),
              onMarkCompleted: () => ref.read(surgeriesControllerProvider.notifier).markCompleted(surgery.id),
              onCancel: () => _cancelSurgery(surgery),
              onSendSms: () => _sendSurgerySms(surgery),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTwoPaneLayout(List<SurgeryRx> surgeries, SurgeryRx? selected) {
    return Padding(
      padding: const EdgeInsets.only(left: 36, right: 36, bottom: 28),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left Pane: Surgeries List
          Expanded(
            flex: 5,
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: surgeries.length,
              itemBuilder: (context, idx) {
                final s = surgeries[idx];
                final isSel = selected?.id == s.id;
                return _ModernSurgeryCard(
                  surgery: s,
                  isSelected: isSel,
                  onTap: () {
                    ref.read(surgeriesControllerProvider.notifier).selectSurgery(s.id);
                  },
                  onPickDate: () => _pickDateForSurgery(s),
                  onMarkCompleted: () => ref.read(surgeriesControllerProvider.notifier).markCompleted(s.id),
                  onCancel: () => _cancelSurgery(s),
                  onSendSms: () => _sendSurgerySms(s),
                );
              },
            ),
          ),
          const SizedBox(width: 24),

          // Right Pane: Detail Panel
          Expanded(
            flex: 6,
            child: selected == null
                ? RxCard(
                    child: Center(
                      child: Text(
                        'Select a procedure to view details',
                        style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textMuted),
                      ),
                    ),
                  )
                : RxCard(
                    padding: const EdgeInsets.all(24),
                    child: _ModernSurgeryDetailPanel(
                      surgery: selected,
                      onCall: () => _makePhoneCall(selected.phone),
                      onPickDate: () => _pickDateForSurgery(selected),
                      onMarkCompleted: () => ref.read(surgeriesControllerProvider.notifier).markCompleted(selected.id),
                      onCancel: () => _cancelSurgery(selected),
                      onSendSms: () => _sendSurgerySms(selected),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ModernSurgeryCard extends StatelessWidget {
  final SurgeryRx surgery;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onPickDate;
  final VoidCallback onMarkCompleted;
  final VoidCallback onCancel;
  final VoidCallback onSendSms;

  const _ModernSurgeryCard({
    required this.surgery,
    required this.isSelected,
    required this.onTap,
    required this.onPickDate,
    required this.onMarkCompleted,
    required this.onCancel,
    required this.onSendSms,
  });

  @override
  Widget build(BuildContext context) {
    final isAwaiting = surgery.isAwaitingDate;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isSelected ? RxTokens.lightBlueBg : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected
              ? RxTokens.primaryBlue
              : (isAwaiting ? const Color(0xFFF59E0B) : Colors.transparent),
          width: isSelected ? 1.5 : (isAwaiting ? 1.2 : 0),
        ),
        boxShadow: RxTokens.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ...surgery.procedureType.split(',').map((type) {
                      final trimmed = type.trim();
                      if (trimmed.isEmpty) return const SizedBox.shrink();
                      return Container(
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: RxTokens.inputFill,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          trimmed.toUpperCase(),
                          style: GoogleFonts.firaCode(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: RxTokens.primaryBlue,
                          ),
                        ),
                      );
                    }),
                    if (surgery.source == SurgerySource.doctor)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: RxTokens.softBluePill,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Doctor Order',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            color: RxTokens.primaryBlue,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    const Spacer(),
                    _buildStatusPill(surgery),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  surgery.procedureName,
                  style: GoogleFonts.inter(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: RxTokens.textDark,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${surgery.patientName} (${RxFormatters.formatPhone(surgery.phone)})',
                  style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textDark, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 4),
                Text(
                  'Dr. ${surgery.doctorName} · ${surgery.location}',
                  style: GoogleFonts.inter(fontSize: 12.5, color: RxTokens.textMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.event_rounded,
                      size: 15,
                      color: surgery.surgeryDate != null ? RxTokens.primaryBlue : const Color(0xFFD97706),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      surgery.surgeryDate != null
                          ? RxFormatters.formatDateShort(surgery.surgeryDate!)
                          : 'Awaiting date selection',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: surgery.surgeryDate != null ? RxTokens.textDark : const Color(0xFFD97706),
                      ),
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

  Widget _buildStatusPill(SurgeryRx surgery) {
    if (surgery.isAwaitingDate) {
      return const RxStatusBadge(label: 'NEEDS DATE', bgColor: Color(0xFFFEF3C7), textColor: Color(0xFFB45309));
    }
    if (surgery.isCompleted) {
      return const RxStatusBadge(label: 'COMPLETED', bgColor: Color(0xFFDCFCE7), textColor: Color(0xFF15803D));
    }
    if (surgery.isCancelled) {
      return const RxStatusBadge(label: 'CANCELLED', bgColor: Color(0xFFFEE2E2), textColor: Color(0xFFDC2626));
    }
    return const RxStatusBadge(label: 'SCHEDULED', bgColor: Color(0xFFEBF3FC), textColor: RxTokens.primaryBlue);
  }
}

class _ModernSurgeryDetailPanel extends StatelessWidget {
  final SurgeryRx surgery;
  final VoidCallback onCall;
  final VoidCallback onPickDate;
  final VoidCallback onMarkCompleted;
  final VoidCallback onCancel;
  final VoidCallback onSendSms;

  const _ModernSurgeryDetailPanel({
    required this.surgery,
    required this.onCall,
    required this.onPickDate,
    required this.onMarkCompleted,
    required this.onCancel,
    required this.onSendSms,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Procedure Details',
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: RxTokens.textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  surgery.id,
                  style: GoogleFonts.firaCode(fontSize: 12.5, color: RxTokens.primaryBlue, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            _buildStatusPill(surgery),
          ],
        ),
        const SizedBox(height: 20),

        // Patient Box
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: RxTokens.inputFill,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: RxTokens.primaryBlue,
                child: Text(
                  surgery.patientName.isNotEmpty ? surgery.patientName[0].toUpperCase() : 'P',
                  style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      surgery.patientName,
                      style: GoogleFonts.inter(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: RxTokens.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      RxFormatters.formatPhone(surgery.phone),
                      style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textMuted),
                    ),
                  ],
                ),
              ),
              IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.phone_rounded, color: RxTokens.primaryBlue, size: 20),
                tooltip: 'Call Patient',
                onPressed: onCall,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Procedure Specs
        _buildMetaRow('Procedure', surgery.procedureName),
        _buildMetaRow('Classification', surgery.procedureType),
        _buildMetaRow('Surgeon', 'Dr. ${surgery.doctorName}'),
        _buildMetaRow('Location / OT', surgery.location),
        _buildMetaRow(
          'Surgery Date',
          surgery.surgeryDate != null
              ? RxFormatters.formatDateShort(surgery.surgeryDate!)
              : 'Awaiting scheduling',
        ),
        if (surgery.notes != null && surgery.notes!.isNotEmpty)
          _buildMetaRow('Clinical Notes', surgery.notes!),

        const SizedBox(height: 24),

        // Action Buttons
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            if (surgery.isAwaitingDate)
              RxPrimaryButton(
                label: 'Pick Surgery Date',
                icon: Icons.calendar_month_rounded,
                height: 42,
                onPressed: onPickDate,
              ),
            if (surgery.isScheduled) ...[
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: RxTokens.inputFill,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.edit_calendar_rounded, size: 18, color: RxTokens.textDark),
                label: Text(
                  'Change Date',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.textDark),
                ),
                onPressed: onPickDate,
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: RxTokens.inputFill,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.sms_outlined, size: 18, color: RxTokens.textDark),
                label: Text(
                  'Send Notice SMS',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.textDark),
                ),
                onPressed: onSendSms,
              ),
              RxPrimaryButton(
                label: 'Mark Done',
                icon: Icons.check_circle_rounded,
                height: 42,
                onPressed: onMarkCompleted,
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFEF4444)),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: onCancel,
                child: Text(
                  'Cancel',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFFEF4444)),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildMetaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(label, style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textMuted)),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w600, color: RxTokens.textDark),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusPill(SurgeryRx surgery) {
    if (surgery.isAwaitingDate) {
      return const RxStatusBadge(label: 'NEEDS DATE', bgColor: Color(0xFFFEF3C7), textColor: Color(0xFFB45309));
    }
    if (surgery.isCompleted) {
      return const RxStatusBadge(label: 'COMPLETED', bgColor: Color(0xFFDCFCE7), textColor: Color(0xFF15803D));
    }
    if (surgery.isCancelled) {
      return const RxStatusBadge(label: 'CANCELLED', bgColor: Color(0xFFFEE2E2), textColor: Color(0xFFDC2626));
    }
    return const RxStatusBadge(label: 'SCHEDULED', bgColor: Color(0xFFEBF3FC), textColor: RxTokens.primaryBlue);
  }
}

/// Modern Add Surgery Editor Sheet / Dialog
class _AddSurgeryEditor extends ConsumerStatefulWidget {
  const _AddSurgeryEditor();

  @override
  ConsumerState<_AddSurgeryEditor> createState() => _AddSurgeryEditorState();
}

class _AddSurgeryEditorState extends ConsumerState<_AddSurgeryEditor> {
  PatientRx? _selectedPatient;
  String? _selectedDoctorId;
  String _procedure = '';
  bool _isCustomProcedure = false;
  final _customProcCtrl = TextEditingController();
  final Set<String> _selectedProcedureTypes = {'Elective'};
  DateTime? _surgeryDate;
  String _location = '';
  bool _isCustomLocation = false;
  final _customLocCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  final List<String> _types = ['Minor', 'Major', 'Elective', 'Emergency'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final config = ref.read(clinicConfigStreamProvider).value;
      if (config != null) {
        setState(() {
          _selectedDoctorId = config.doctors.firstOrNull?.id;
          _procedure = config.procedures.firstOrNull ?? 'Knee Arthroscopy';
          _location = config.surgeryLocations.firstOrNull ?? 'OR-1, Main Surgical Wing';
        });
      }
    });
  }

  @override
  void dispose() {
    _customProcCtrl.dispose();
    _customLocCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_selectedPatient == null || _selectedDoctorId == null || _selectedProcedureTypes.isEmpty) return;
    final config = ref.read(clinicConfigStreamProvider).value ?? const ClinicConfig();
    final doc = config.doctors.firstWhere((d) => d.id == _selectedDoctorId, orElse: () => config.doctors.first);
    final procName = _isCustomProcedure ? _customProcCtrl.text.trim() : _procedure;
    final locName = _isCustomLocation ? _customLocCtrl.text.trim() : _location;

    if (procName.isEmpty || locName.isEmpty) return;

    final staff = await ref.read(staffRepositoryProvider).getCurrentStaff();
    final now = DateTime.now();

    final surgery = SurgeryRx(
      id: 'SURG-${now.millisecondsSinceEpoch}',
      patientId: _selectedPatient!.id,
      patientName: _selectedPatient!.name,
      phone: _selectedPatient!.phone,
      doctorId: doc.id,
      doctorName: doc.name,
      procedureName: procName,
      procedureType: _selectedProcedureTypes.join(', '),
      surgeryDate: _surgeryDate,
      dateStatus: _surgeryDate != null ? SurgeryDateStatus.scheduled : SurgeryDateStatus.awaitingReception,
      location: locName,
      notes: _notesCtrl.text.trim().isNotEmpty ? _notesCtrl.text.trim() : null,
      source: SurgerySource.reception,
      status: SurgeryStatus.scheduled,
      dateHistory: _surgeryDate != null
          ? [SurgeryDateHistoryEntry(date: _surgeryDate!, changedBy: staff.name, changedAt: now)]
          : const [],
      createdAt: now,
      createdBy: staff.name,
      updatedAt: now,
    );

    await ref.read(surgeriesControllerProvider.notifier).createSurgery(surgery);

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Surgery scheduled successfully!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(clinicConfigStreamProvider).value ?? const ClinicConfig();
    final allPatients = ref.watch(patientsStreamProvider).value ?? [];

    return Padding(
      padding: EdgeInsets.only(
        top: 24,
        left: 24,
        right: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Schedule Surgery',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: RxTokens.textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Assign patient, surgeon, procedure & date',
                    style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textMuted),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: RxTokens.textMuted),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: RxTokens.borderLight),
          const SizedBox(height: 16),

          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Patient selection
                  Text(
                    'Patient *',
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.textLabel),
                  ),
                  const SizedBox(height: 6),
                  RxInputContainer(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    child: DropdownButtonFormField<PatientRx>(
                      initialValue: _selectedPatient,
                      isExpanded: true,
                      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: RxTokens.textMuted),
                      decoration: const InputDecoration(
                        hintText: 'Select patient...',
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                      ),
                      items: allPatients.map((p) {
                        return DropdownMenuItem(value: p, child: Text('${p.name} (${RxFormatters.formatPhone(p.phone)})'));
                      }).toList(),
                      onChanged: (p) => setState(() => _selectedPatient = p),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Surgeon
                  Text(
                    'Operating Surgeon *',
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.textLabel),
                  ),
                  const SizedBox(height: 6),
                  RxInputContainer(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedDoctorId,
                      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: RxTokens.textMuted),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                      ),
                      items: config.doctors.map((d) => DropdownMenuItem(value: d.id, child: Text(d.name))).toList(),
                      onChanged: (v) => setState(() => _selectedDoctorId = v),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Procedure Name
                  Text(
                    'Procedure Name *',
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.textLabel),
                  ),
                  const SizedBox(height: 6),
                  RxInputContainer(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    child: DropdownButtonFormField<String>(
                      initialValue: _isCustomProcedure ? 'Other' : _procedure,
                      isExpanded: true,
                      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: RxTokens.textMuted),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                      ),
                      items: [
                        ...config.procedures.map((p) => DropdownMenuItem(value: p, child: Text(p))),
                        const DropdownMenuItem(value: 'Other', child: Text('Other (Custom)...')),
                      ],
                      onChanged: (v) {
                        setState(() {
                          if (v == 'Other') {
                            _isCustomProcedure = true;
                          } else {
                            _isCustomProcedure = false;
                            _procedure = v ?? '';
                          }
                        });
                      },
                    ),
                  ),
                  if (_isCustomProcedure) ...[
                    const SizedBox(height: 8),
                    RxInputContainer(
                      child: TextField(
                        controller: _customProcCtrl,
                        style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textDark),
                        decoration: const InputDecoration(
                          hintText: 'Type procedure name...',
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // Procedure Type (multi-select)
                  Text(
                    'Procedure Classification * (Select all that apply)',
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.textLabel),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _types.map((t) {
                      final isSel = _selectedProcedureTypes.contains(t);
                      return FilterChip(
                        label: Text(
                          t,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                            color: isSel ? Colors.white : RxTokens.textLabel,
                          ),
                        ),
                        selected: isSel,
                        selectedColor: RxTokens.primaryBlue,
                        backgroundColor: RxTokens.inputFill,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        showCheckmark: false,
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _selectedProcedureTypes.add(t);
                            } else {
                              if (_selectedProcedureTypes.length > 1) {
                                _selectedProcedureTypes.remove(t);
                              }
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  // Date
                  Text(
                    'Surgery Date (Optional)',
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.textLabel),
                  ),
                  const SizedBox(height: 6),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () async {
                      final now = DateTime.now();
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _surgeryDate ?? now,
                        firstDate: now,
                        lastDate: now.add(const Duration(days: 365)),
                      );
                      if (d != null) setState(() => _surgeryDate = d);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: RxTokens.inputFill,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today_rounded, size: 18, color: RxTokens.primaryBlue),
                          const SizedBox(width: 10),
                          Text(
                            _surgeryDate != null
                                ? RxFormatters.formatDateShort(_surgeryDate!)
                                : 'Select date (or leave for later)',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: _surgeryDate != null ? FontWeight.w700 : FontWeight.w400,
                              color: _surgeryDate != null ? RxTokens.textDark : RxTokens.textHint,
                            ),
                          ),
                          const Spacer(),
                          if (_surgeryDate != null)
                            GestureDetector(
                              onTap: () => setState(() => _surgeryDate = null),
                              child: const Icon(Icons.close_rounded, size: 18, color: RxTokens.textMuted),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Location
                  Text(
                    'Location / Operating Theatre *',
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.textLabel),
                  ),
                  const SizedBox(height: 6),
                  RxInputContainer(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    child: DropdownButtonFormField<String>(
                      initialValue: _isCustomLocation ? 'Other' : _location,
                      isExpanded: true,
                      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: RxTokens.textMuted),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                      ),
                      items: [
                        ...config.surgeryLocations.map((l) => DropdownMenuItem(value: l, child: Text(l))),
                        const DropdownMenuItem(value: 'Other', child: Text('Other location...')),
                      ],
                      onChanged: (v) {
                        setState(() {
                          if (v == 'Other') {
                            _isCustomLocation = true;
                          } else {
                            _isCustomLocation = false;
                            _location = v ?? '';
                          }
                        });
                      },
                    ),
                  ),
                  if (_isCustomLocation) ...[
                    const SizedBox(height: 8),
                    RxInputContainer(
                      child: TextField(
                        controller: _customLocCtrl,
                        style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textDark),
                        decoration: const InputDecoration(
                          hintText: 'Type location name...',
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // Notes
                  Text(
                    'Pre-Op Notes (Optional)',
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.textLabel),
                  ),
                  const SizedBox(height: 6),
                  RxInputContainer(
                    child: TextField(
                      controller: _notesCtrl,
                      maxLines: 2,
                      maxLength: 200,
                      style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textDark),
                      decoration: const InputDecoration(
                        hintText: 'e.g. Implant required, blood units on standby...',
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            child: RxPrimaryButton(
              label: 'Schedule Procedure',
              icon: Icons.check_circle_outline_rounded,
              height: 48,
              onPressed: _selectedPatient != null && _selectedProcedureTypes.isNotEmpty ? _save : null,
            ),
          ),
        ],
      ),
    );
  }
}
