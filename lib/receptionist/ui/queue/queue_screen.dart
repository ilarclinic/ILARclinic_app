import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/models/clinic_config_rx.dart';
import '../../data/models/sms_log_rx.dart';
import '../../data/models/visit_rx.dart';
import '../../providers/receptionist_providers.dart';
import '../breakpoints.dart';
import '../shared/rx_formatters.dart';
import '../shared/rx_ui.dart';
import '../shared/sms_send_dialog.dart';
import 'queue_controller.dart';

class QueueScreen extends ConsumerStatefulWidget {
  const QueueScreen({super.key});

  @override
  ConsumerState<QueueScreen> createState() => _QueueScreenState();
}

class _QueueScreenState extends ConsumerState<QueueScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showCancelDialog(VisitRx visit) {
    String selectedReason = 'Patient requested cancellation';
    final customCtrl = TextEditingController();
    final chips = [
      'Patient requested cancellation',
      'Patient unwell / emergency',
      'Doctor unavailable',
      'Wrong date selected',
      'Other',
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'Cancel Appointment?',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: RxTokens.textDark,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cancelling visit for ${visit.patientName} (Token #${visit.tokenNo}) with Dr. ${visit.doctorName}.',
                style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textMuted),
              ),
              const SizedBox(height: 16),
              Text(
                'Reason:',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: RxTokens.textLabel,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: chips.map((c) {
                  final isSel = selectedReason == c;
                  return ChoiceChip(
                    label: Text(
                      c,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                        color: isSel ? RxTokens.primaryBlue : RxTokens.textLabel,
                      ),
                    ),
                    selected: isSel,
                    selectedColor: RxTokens.softBluePill,
                    backgroundColor: RxTokens.inputFill,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: isSel ? RxTokens.primaryBlue : Colors.transparent,
                      ),
                    ),
                    showCheckmark: false,
                    onSelected: (_) {
                      setDlgState(() => selectedReason = c);
                    },
                  );
                }).toList(),
              ),
              if (selectedReason == 'Other') ...[
                const SizedBox(height: 12),
                RxInputContainer(
                  child: TextField(
                    controller: customCtrl,
                    style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textDark),
                    decoration: InputDecoration(
                      hintText: 'Enter reason...',
                      hintStyle: GoogleFonts.inter(fontSize: 14, color: RxTokens.textHint),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Back',
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: RxTokens.textMuted),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                final reason = selectedReason == 'Other' && customCtrl.text.isNotEmpty
                    ? customCtrl.text
                    : selectedReason;
                ref.read(queueControllerProvider.notifier).cancel(visit.id, reason);
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Appointment cancelled')),
                );
              },
              child: Text(
                'Cancel Visit',
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white),
              ),
            ),
          ],
        ),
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
    final queueState = ref.watch(queueControllerProvider);
    final allVisits = ref.watch(visitsStreamProvider).value ?? [];
    final config = ref.watch(clinicConfigStreamProvider).value ?? const ClinicConfig();
    final ctrl = ref.read(queueControllerProvider.notifier);

    final filteredVisits = ctrl.sortAndFilterVisits(allVisits);
    final isDesktop = RxBreakpoints.isDesktop(context);

    VisitRx? selectedVisit;
    if (queueState.selectedVisitId != null) {
      selectedVisit = filteredVisits.where((v) => v.id == queueState.selectedVisitId).firstOrNull;
    }
    selectedVisit ??= filteredVisits.firstOrNull;

    return Container(
      color: RxTokens.canvasBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header & Modern Filter Bar ────────────────────────────────────
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop ? 36 : 16,
              vertical: isDesktop ? 24 : 16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RxPageHeader(
                  title: 'Queue',
                  subtitle: 'Live patient visits and consultations',
                  trailing: isDesktop
                      ? RxPrimaryButton(
                          label: 'Add patient',
                          icon: Icons.person_add_rounded,
                          height: 42,
                          onPressed: () => context.go('/receptionist/new-patient'),
                        )
                      : null,
                ),
                const SizedBox(height: 18),

                // Filters Row (Search, Doctor, Calendar)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 700;

                    final calendarBtn = Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      elevation: 0,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: queueState.selectedDate,
                            firstDate: DateTime.now().subtract(const Duration(days: 90)),
                            lastDate: DateTime.now().add(const Duration(days: 90)),
                          );
                          if (picked != null) ctrl.setDate(picked);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: RxTokens.cardShadow,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.calendar_month_rounded, size: 18, color: RxTokens.primaryBlue),
                              const SizedBox(width: 8),
                              Text(
                                RxFormatters.formatDateShort(queueState.selectedDate),
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: RxTokens.textDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );

                    final doctorDropdown = RxInputContainer(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                      child: DropdownButtonFormField<String?>(
                        initialValue: queueState.selectedDoctorId,
                        isExpanded: true,
                        icon: const Icon(Icons.keyboard_arrow_down_rounded, color: RxTokens.textMuted),
                        style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textDark),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 10),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('All Doctors', overflow: TextOverflow.ellipsis),
                          ),
                          ...config.doctors.map((d) {
                            return DropdownMenuItem<String?>(
                              value: d.id,
                              child: Text(d.name, overflow: TextOverflow.ellipsis),
                            );
                          }),
                        ],
                        onChanged: (val) => ctrl.setDoctor(val),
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
                                hintText: 'Search patient, phone or token...',
                                hintStyle: GoogleFonts.inter(fontSize: 14, color: RxTokens.textHint),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              onChanged: (val) => ctrl.setSearchQuery(val),
                            ),
                          ),
                          if (queueState.searchQuery.isNotEmpty)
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
                          Row(
                            children: [
                              Expanded(child: doctorDropdown),
                              const SizedBox(width: 10),
                              calendarBtn,
                            ],
                          ),
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(flex: 4, child: searchField),
                        const SizedBox(width: 12),
                        Expanded(flex: 3, child: doctorDropdown),
                        const SizedBox(width: 12),
                        calendarBtn,
                      ],
                    );
                  },
                ),
              ],
            ),
          ),

          // ── Main Content Area ─────────────────────────────────────────────
          Expanded(
            child: filteredVisits.isEmpty
                ? _buildEmptyState(context, queueState.isToday)
                : (isDesktop
                    ? _buildTwoPaneLayout(filteredVisits, selectedVisit)
                    : _buildSingleListLayout(filteredVisits)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, bool isToday) {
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
            child: const Icon(Icons.people_outline_rounded, size: 48, color: RxTokens.textMuted),
          ),
          const SizedBox(height: 16),
          Text(
            'No patients for this date',
            style: GoogleFonts.inter(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: RxTokens.textDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Patients added to the queue will appear here live.',
            style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textMuted),
          ),
          const SizedBox(height: 20),
          if (isToday)
            RxPrimaryButton(
              label: 'Add Walk-in Patient',
              icon: Icons.person_add_rounded,
              onPressed: () => context.go('/receptionist/new-patient'),
            ),
        ],
      ),
    );
  }

  Widget _buildSingleListLayout(List<VisitRx> visits) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: visits.length,
      itemBuilder: (context, idx) {
        final v = visits[idx];
        return _ModernVisitCard(
          visit: v,
          isSelected: false,
          onTap: () {
            _showVisitDetailsBottomSheet(context, v);
          },
          onCheckIn: () => ref.read(queueControllerProvider.notifier).checkIn(v.id),
          onMarkUrgent: (isUrgent) => ref.read(queueControllerProvider.notifier).markUrgent(v.id, isUrgent),
          onCancel: () => _showCancelDialog(v),
          onNoShow: () => ref.read(queueControllerProvider.notifier).markNoShow(v.id),
          onCall: () => _makePhoneCall(v.phone),
          onCreateBill: () => context.go('/receptionist/billing?patientId=${v.patientId}'),
          onSendSms: () => _sendVisitSms(v),
        );
      },
    );
  }

  void _showVisitDetailsBottomSheet(BuildContext context, VisitRx v) {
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
          child: _ModernVisitDetailPanel(
            visit: v,
            onCheckIn: () => ref.read(queueControllerProvider.notifier).checkIn(v.id),
            onMarkUrgent: (isUrgent) => ref.read(queueControllerProvider.notifier).markUrgent(v.id, isUrgent),
            onCancel: () => _showCancelDialog(v),
            onNoShow: () => ref.read(queueControllerProvider.notifier).markNoShow(v.id),
            onCall: () => _makePhoneCall(v.phone),
            onCreateBill: () => context.go('/receptionist/billing?patientId=${v.patientId}'),
            onSendSms: () => _sendVisitSms(v),
          ),
        ),
      ),
    );
  }

  void _sendVisitSms(VisitRx v) {
    SmsSendDialog.show(
      context,
      recipients: [
        SmsRecipient(
          patientId: v.patientId,
          patientName: v.patientName,
          phone: v.phone,
          doctorName: v.doctorName,
          date: RxFormatters.formatDateShort(DateTime.tryParse(v.date) ?? DateTime.now()),
        ),
      ],
      kind: SmsKind.queue,
    );
  }

  Widget _buildTwoPaneLayout(List<VisitRx> visits, VisitRx? selected) {
    return Padding(
      padding: const EdgeInsets.only(left: 36, right: 36, bottom: 28),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left Pane: List of visits
          Expanded(
            flex: 5,
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: visits.length,
              itemBuilder: (context, idx) {
                final v = visits[idx];
                final isSel = selected?.id == v.id;
                return _ModernVisitCard(
                  visit: v,
                  isSelected: isSel,
                  onTap: () {
                    ref.read(queueControllerProvider.notifier).selectVisit(v.id);
                  },
                  onCheckIn: () => ref.read(queueControllerProvider.notifier).checkIn(v.id),
                  onMarkUrgent: (isUrgent) => ref.read(queueControllerProvider.notifier).markUrgent(v.id, isUrgent),
                  onCancel: () => _showCancelDialog(v),
                  onNoShow: () => ref.read(queueControllerProvider.notifier).markNoShow(v.id),
                  onCall: () => _makePhoneCall(v.phone),
                  onCreateBill: () => context.go('/receptionist/billing?patientId=${v.patientId}'),
                  onSendSms: () => _sendVisitSms(v),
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
                        'Select an appointment to view details',
                        style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textMuted),
                      ),
                    ),
                  )
                : RxCard(
                    padding: const EdgeInsets.all(24),
                    child: _ModernVisitDetailPanel(
                      visit: selected,
                      onCheckIn: () => ref.read(queueControllerProvider.notifier).checkIn(selected.id),
                      onMarkUrgent: (isUrgent) => ref.read(queueControllerProvider.notifier).markUrgent(selected.id, isUrgent),
                      onCancel: () => _showCancelDialog(selected),
                      onNoShow: () => ref.read(queueControllerProvider.notifier).markNoShow(selected.id),
                      onCall: () => _makePhoneCall(selected.phone),
                      onCreateBill: () => context.go('/receptionist/billing?patientId=${selected.patientId}'),
                      onSendSms: () => _sendVisitSms(selected),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ModernVisitCard extends StatelessWidget {
  final VisitRx visit;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onCheckIn;
  final ValueChanged<bool> onMarkUrgent;
  final VoidCallback onCancel;
  final VoidCallback onNoShow;
  final VoidCallback onCall;
  final VoidCallback onCreateBill;
  final VoidCallback onSendSms;

  const _ModernVisitCard({
    required this.visit,
    required this.isSelected,
    required this.onTap,
    required this.onCheckIn,
    required this.onMarkUrgent,
    required this.onCancel,
    required this.onNoShow,
    required this.onCall,
    required this.onCreateBill,
    required this.onSendSms,
  });

  @override
  Widget build(BuildContext context) {
    final isOnline = visit.source == VisitSource.online;
    final timeStr = isOnline && visit.slotStart != null
        ? RxFormatters.formatTime(visit.slotStart!)
        : (visit.checkInAt != null ? RxFormatters.formatTime(visit.checkInAt!) : 'Arrived');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isSelected ? RxTokens.lightBlueBg : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected
              ? RxTokens.primaryBlue
              : (visit.isUrgent ? const Color(0xFFEF4444) : Colors.transparent),
          width: isSelected ? 1.5 : (visit.isUrgent ? 1.2 : 0),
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
                // Top Row: Token, Source Badge, Urgent pill, Status
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isSelected ? RxTokens.primaryBlue : RxTokens.softBluePill,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '#${visit.tokenNo}',
                        style: GoogleFonts.firaCode(
                          fontWeight: FontWeight.w700,
                          color: isSelected ? Colors.white : RxTokens.primaryBlue,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: RxTokens.inputFill,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isOnline ? 'Online' : 'Walk-in',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: RxTokens.textMuted,
                        ),
                      ),
                    ),
                    if (visit.isUrgent) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'URGENT',
                          style: GoogleFonts.inter(
                            color: const Color(0xFFDC2626),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    _buildStatusBadge(visit.status),
                  ],
                ),
                const SizedBox(height: 12),

                // Patient Name and Doctor
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: isSelected ? RxTokens.primaryBlue : RxTokens.softBluePill,
                      child: Text(
                        visit.patientName.isNotEmpty ? visit.patientName[0].toUpperCase() : 'P',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: isSelected ? Colors.white : RxTokens.primaryBlue,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            visit.patientName,
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: RxTokens.textDark,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Dr. ${visit.doctorName} · $timeStr',
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              color: RxTokens.textMuted,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (isSelected)
                      const Icon(Icons.check_circle_rounded, color: RxTokens.primaryBlue, size: 20),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(VisitStatus status) {
    switch (status) {
      case VisitStatus.waiting:
        return const RxStatusBadge(label: 'Waiting', bgColor: Color(0xFFFEF3C7), textColor: Color(0xFFB45309));
      case VisitStatus.booked:
        return const RxStatusBadge(label: 'Booked', bgColor: Color(0xFFEFF6FF), textColor: Color(0xFF1D4ED8));
      case VisitStatus.inConsultation:
        return const RxStatusBadge(label: 'In Room', bgColor: Color(0xFFF3E8FF), textColor: Color(0xFF7E22CE));
      case VisitStatus.completed:
        return const RxStatusBadge(label: 'Completed', bgColor: Color(0xFFDCFCE7), textColor: Color(0xFF15803D));
      case VisitStatus.cancelled:
        return const RxStatusBadge(label: 'Cancelled', bgColor: Color(0xFFFEE2E2), textColor: Color(0xFFDC2626));
      case VisitStatus.noShow:
        return const RxStatusBadge(label: 'No Show', bgColor: Color(0xFFF1F5F9), textColor: Color(0xFF64748B));
    }
  }
}

class _ModernVisitDetailPanel extends StatelessWidget {
  final VisitRx visit;
  final VoidCallback onCheckIn;
  final ValueChanged<bool> onMarkUrgent;
  final VoidCallback onCancel;
  final VoidCallback onNoShow;
  final VoidCallback onCall;
  final VoidCallback onCreateBill;
  final VoidCallback onSendSms;

  const _ModernVisitDetailPanel({
    required this.visit,
    required this.onCheckIn,
    required this.onMarkUrgent,
    required this.onCancel,
    required this.onNoShow,
    required this.onCall,
    required this.onCreateBill,
    required this.onSendSms,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header Row: Title & Token
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Visit Details',
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: RxTokens.textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Token #${visit.tokenNo} · ${visit.date}',
                  style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textMuted),
                ),
              ],
            ),
            _buildStatusBadge(visit.status),
          ],
        ),
        const SizedBox(height: 20),

        // Patient Card Info Box
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: RxTokens.inputFill,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: RxTokens.primaryBlue,
                child: Text(
                  visit.patientName.isNotEmpty ? visit.patientName[0].toUpperCase() : 'P',
                  style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      visit.patientName,
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: RxTokens.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${visit.ageLabel} · ${visit.gender} · ${RxFormatters.formatPhone(visit.phone)}',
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

        // Metadata Grid
        _buildMetaRow('Doctor', 'Dr. ${visit.doctorName}'),
        _buildMetaRow('Booking Source', visit.source == VisitSource.online ? 'Online Booking' : 'Walk-in Desk'),
        if (visit.checkInAt != null)
          _buildMetaRow('Check-in Time', RxFormatters.formatTime(visit.checkInAt!)),
        if (visit.reason != null && visit.reason!.isNotEmpty)
          _buildMetaRow('Reason for visit', visit.reason!),
        if (visit.cancelReason != null)
          _buildMetaRow('Cancellation Reason', visit.cancelReason!),

        if (visit.status == VisitStatus.cancelled) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Row(
              children: [
                const Icon(Icons.cancel_rounded,
                    color: Color(0xFFDC2626), size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Appointment Cancelled',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF991B1B),
                        ),
                      ),
                      if (visit.cancelReason != null &&
                          visit.cancelReason!.isNotEmpty)
                        Text(
                          'Reason: ${visit.cancelReason}',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: const Color(0xFFB91C1C),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 24),

        // Quick Actions
        Text(
          'Quick Actions',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: RxTokens.textDark,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            if (visit.status == VisitStatus.booked)
              RxPrimaryButton(
                label: 'Check In Patient',
                icon: Icons.check_rounded,
                height: 40,
                onPressed: onCheckIn,
              ),
            if (visit.status == VisitStatus.waiting)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: visit.isUrgent ? RxTokens.textDark : const Color(0xFFEF4444),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.priority_high_rounded, color: Colors.white, size: 16),
                label: Text(
                  visit.isUrgent ? 'Unmark Urgent' : 'Mark as Urgent',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
                ),
                onPressed: () => onMarkUrgent(!visit.isUrgent),
              ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: RxTokens.inputFill,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: const Icon(Icons.receipt_long_rounded, size: 16, color: RxTokens.primaryBlue),
              label: Text(
                'Create Bill',
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.primaryBlue),
              ),
              onPressed: onCreateBill,
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: RxTokens.inputFill,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: const Icon(Icons.sms_outlined, size: 16, color: RxTokens.textDark),
              label: Text(
                'Send SMS',
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.textDark),
              ),
              onPressed: onSendSms,
            ),
            if (visit.status == VisitStatus.booked || visit.status == VisitStatus.waiting)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFEF4444)),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.close_rounded, size: 16, color: Color(0xFFEF4444)),
                label: Text(
                  'Cancel',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFFEF4444)),
                ),
                onPressed: onCancel,
              ),
            if (visit.status == VisitStatus.booked)
              TextButton(
                onPressed: onNoShow,
                child: Text(
                  'Mark No Show',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.textMuted),
                ),
              ),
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
            child: Text(
              label,
              style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: RxTokens.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(VisitStatus status) {
    switch (status) {
      case VisitStatus.waiting:
        return const RxStatusBadge(label: 'Waiting', bgColor: Color(0xFFFEF3C7), textColor: Color(0xFFB45309));
      case VisitStatus.booked:
        return const RxStatusBadge(label: 'Booked', bgColor: Color(0xFFEFF6FF), textColor: Color(0xFF1D4ED8));
      case VisitStatus.inConsultation:
        return const RxStatusBadge(label: 'In Room', bgColor: Color(0xFFF3E8FF), textColor: Color(0xFF7E22CE));
      case VisitStatus.completed:
        return const RxStatusBadge(label: 'Completed', bgColor: Color(0xFFDCFCE7), textColor: Color(0xFF15803D));
      case VisitStatus.cancelled:
        return const RxStatusBadge(label: 'Cancelled', bgColor: Color(0xFFFEE2E2), textColor: Color(0xFFDC2626));
      case VisitStatus.noShow:
        return const RxStatusBadge(label: 'No Show', bgColor: Color(0xFFF1F5F9), textColor: Color(0xFF64748B));
    }
  }
}
