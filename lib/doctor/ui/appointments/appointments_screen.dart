import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/booking_decision_helper.dart';
import '../../../core/services/clinic_notification_service.dart';
import '../../../core/services/sound_service.dart';
import '../../../shared/widgets/center_loading_overlay.dart';
import '../../../receptionist/data/models/patient_rx.dart';
import '../../../receptionist/data/models/visit_rx.dart';
import '../../../receptionist/providers/receptionist_providers.dart';
import '../../../receptionist/ui/breakpoints.dart';
import '../../../receptionist/ui/shared/rx_formatters.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';
import '../../data/models/bell_call_rx.dart';
import '../../providers/doctor_providers.dart';
import '../../providers/doctor_session_provider.dart';

class DoctorAppointmentsScreen extends ConsumerStatefulWidget {
  const DoctorAppointmentsScreen({super.key});

  @override
  ConsumerState<DoctorAppointmentsScreen> createState() =>
      _DoctorAppointmentsScreenState();
}

class _DoctorAppointmentsScreenState
    extends ConsumerState<DoctorAppointmentsScreen> {
  DateTime _selectedDate = DateTime.now();
  String _selectedFilter = 'All'; // 'All', 'Waiting', 'Done'
  String? _selectedVisitId;

  // Bell Call state
  bool _isBellDebounced = false;
  Timer? _bellDebounceTimer;

  @override
  void dispose() {
    _bellDebounceTimer?.cancel();
    super.dispose();
  }

  void _ringCallBell() async {
    if (_isBellDebounced) return;

    final doctor = ref.read(doctorSessionProvider);
    await ref
        .read(bellCallsRepositoryProvider)
        .ringBell(doctor.id, doctor.name);

    setState(() => _isBellDebounced = true);
    _bellDebounceTimer?.cancel();
    // Re-enable in 1800 ms (less than 2 seconds, matching MP3 audio duration)
    _bellDebounceTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _isBellDebounced = false);
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Reception call bell rung for ${doctor.name}'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _stopCallBell() async {
    final doctor = ref.read(doctorSessionProvider);
    _bellDebounceTimer?.cancel();
    await SoundService.stopDoorbellChime();
    await ref.read(bellCallsRepositoryProvider).stopBell(doctor.id);

    if (mounted) {
      setState(() => _isBellDebounced = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Call bell stopped'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  void _openUnavailableSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _DoctorUnavailableSheet(initialDate: _selectedDate),
    );
  }

  Future<void> _confirmAppointment(VisitRx visit) async {
    await CenterLoadingOverlay.run(
      context,
      () => BookingDecisionHelper.acceptBooking(
        ref,
        visitId: visit.id,
        appointmentId: visit.appointmentId,
        patientPhone: visit.phone,
        patientName: visit.patientName,
        doctorId: visit.doctorId,
        slotStart: visit.slotStart,
        setVisitWaiting: () =>
            ref.read(visitsRepositoryProvider).setStatus(visit.id, VisitStatus.waiting),
      ),
      message: 'Confirming appointment...',
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Appointment confirmed for ${visit.patientName}. Patient has been notified in-app.',
          ),
          backgroundColor: const Color(0xFF16A34A),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _callPatient(String phone) async {
    final cleanDigits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri.parse('tel:$cleanDigits');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open phone dialer for $phone'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _openCancelAppointmentSheet(VisitRx visit) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _CancelAppointmentSheet(visit: visit),
    );
  }

  Future<void> _handleStartConsulting(
    VisitRx visit,
    List<VisitRx> allDoctorVisits,
  ) async {
    final visitsRepo = ref.read(visitsRepositoryProvider);

    // Rule: Only one patient can be in consultation at a time per doctor
    final activePatient = allDoctorVisits
        .where((v) => v.status == VisitStatus.inConsultation)
        .firstOrNull;
    if (activePatient != null && activePatient.id != visit.id) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'Patient in Consultation',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: RxTokens.textDark,
            ),
          ),
          content: Text(
            '${activePatient.patientName} is currently in consultation. Complete their visit before starting with ${visit.patientName}?',
            style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textMuted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                'Cancel',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w600,
                  color: RxTokens.textMuted,
                ),
              ),
            ),
            RxPrimaryButton(
              label: 'Complete and Start Next',
              height: 40,
              onPressed: () async {
                await visitsRepo.complete(activePatient.id);
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              },
            ),
          ],
        ),
      );
      if (proceed != true) return;
      if (!mounted) return;
    }

    // Check if booked but not checked in
    if (visit.status == VisitStatus.booked) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'Not Checked In Yet',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: RxTokens.textDark,
            ),
          ),
          content: Text(
            '${visit.patientName} has not been checked in by reception yet. Start consultation anyway?',
            style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textMuted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                'Cancel',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w600,
                  color: RxTokens.textMuted,
                ),
              ),
            ),
            RxPrimaryButton(
              label: 'Start Anyway',
              height: 40,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      );
      if (confirm != true) return;
    }

    await visitsRepo.startConsultation(visit.id);
    setState(() => _selectedVisitId = visit.id);

    // Open consultation page
    if (mounted) {
      context.push('/doctor/consultation/${visit.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final doctor = ref.watch(doctorSessionProvider);
    final allVisits = ref.watch(visitsStreamProvider).value ?? [];
    final allPatients = ref.watch(patientsStreamProvider).value ?? [];
    final activeBell = ref.watch(activeBellCallStreamProvider).value;
    final isDesktop = RxBreakpoints.isDesktop(context);
    final isPhone = RxBreakpoints.isPhone(context);

    final selectedDateStr = _selectedDate.toIso8601String().split('T')[0];
    final todayStr = DateTime.now().toIso8601String().split('T')[0];
    final isToday = selectedDateStr == todayStr;
    final isPast = _selectedDate.isBefore(
      DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day),
    );
    final isFuture = _selectedDate.isAfter(
      DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day),
    );

    // Filter to the signed-in doctor's visits on the selected date
    final doctorVisits = allVisits.where((v) {
      final docMatches =
          v.doctorId == doctor.id ||
          v.doctorName.toLowerCase().contains(doctor.id);
      return docMatches && v.date == selectedDateStr;
    }).toList();

    // Sort Queue: in_consultation -> waiting (urgent first, then check-in / slot) -> booked -> completed -> cancelled/no_show
    doctorVisits.sort((a, b) {
      int score(VisitRx v) {
        if (v.status == VisitStatus.inConsultation) return 0;
        if (v.status == VisitStatus.waiting) return v.isUrgent ? 1 : 2;
        if (v.status == VisitStatus.booked) return 3;
        if (v.status == VisitStatus.completed) return 4;
        return 5;
      }

      final scoreA = score(a);
      final scoreB = score(b);
      if (scoreA != scoreB) return scoreA.compareTo(scoreB);

      // Secondary: arrival time or slot time
      final timeA = a.checkInAt ?? a.slotStart ?? DateTime(2099);
      final timeB = b.checkInAt ?? b.slotStart ?? DateTime(2099);
      return timeA.compareTo(timeB);
    });

    final totalCount = doctorVisits.length;
    final pendingCount = doctorVisits
        .where((v) => v.status == VisitStatus.booked)
        .length;
    final waitingCount = doctorVisits
        .where(
          (v) =>
              v.status == VisitStatus.waiting ||
              v.status == VisitStatus.inConsultation,
        )
        .length;
    final doneCount = doctorVisits
        .where((v) => v.status == VisitStatus.completed)
        .length;
    final cancelledCount = doctorVisits
        .where(
          (v) =>
              v.status == VisitStatus.cancelled ||
              v.status == VisitStatus.noShow,
        )
        .length;

    // Filter chips
    final displayVisits = doctorVisits.where((v) {
      if (_selectedFilter == 'Pending') {
        return v.status == VisitStatus.booked;
      }
      if (_selectedFilter == 'Waiting') {
        return v.status == VisitStatus.waiting ||
            v.status == VisitStatus.inConsultation;
      }
      if (_selectedFilter == 'Done') {
        return v.status == VisitStatus.completed;
      }
      if (_selectedFilter == 'Cancelled') {
        return v.status == VisitStatus.cancelled ||
            v.status == VisitStatus.noShow;
      }
      return true;
    }).toList();

    VisitRx? selectedVisit;
    if (_selectedVisitId != null) {
      selectedVisit = doctorVisits
          .where((v) => v.id == _selectedVisitId)
          .firstOrNull;
    }
    selectedVisit ??= doctorVisits.firstOrNull;

    PatientRx? selectedPatient;
    if (selectedVisit != null) {
      selectedPatient = allPatients
          .where((p) => p.id == selectedVisit!.patientId)
          .firstOrNull;
    }

    return Container(
      color: RxTokens.canvasBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 1. Header Toolbar ─────────────────────────────────────────────
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop ? 36 : 16,
              vertical: isDesktop ? 22 : (isPhone ? 12 : 16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Appointments',
                            style: GoogleFonts.inter(
                              fontSize: isPhone ? 20 : 26,
                              fontWeight: FontWeight.w800,
                              color: RxTokens.textDark,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${doctor.name} · ${doctor.specialty}',
                            style: GoogleFonts.inter(
                              fontSize: isPhone ? 12 : 13.5,
                              color: RxTokens.textMuted,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),

                    // Call Bell Button
                    _buildCallBellButton(activeBell, isCompact: isPhone),
                    const SizedBox(width: 8),

                    // Mark Unavailable Button
                    isPhone
                        ? IconButton(
                            style: IconButton.styleFrom(
                              backgroundColor: RxTokens.inputFill,
                              foregroundColor: const Color(0xFFD97706),
                              padding: const EdgeInsets.all(10),
                            ),
                            icon: const Icon(
                              Icons.event_busy_rounded,
                              size: 20,
                            ),
                            tooltip: 'Doctor Unavailable',
                            onPressed: _openUnavailableSheet,
                          )
                        : ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: RxTokens.inputFill,
                              foregroundColor: RxTokens.textDark,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(
                              Icons.event_busy_rounded,
                              size: 18,
                              color: Color(0xFFD97706),
                            ),
                            label: Text(
                              'Unavailable',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onPressed: _openUnavailableSheet,
                          ),
                  ],
                ),
                const SizedBox(height: 12),

                // Date Navigation Bar
                Row(
                  children: [
                    // Date Arrows & Calendar Picker
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: RxTokens.cardShadow,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.chevron_left_rounded,
                              size: 20,
                              color: RxTokens.textDark,
                            ),
                            tooltip: 'Previous Day',
                            onPressed: () {
                              setState(() {
                                _selectedDate = _selectedDate.subtract(
                                  const Duration(days: 1),
                                );
                              });
                            },
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _selectedDate,
                                firstDate: DateTime.now().subtract(
                                  const Duration(days: 365),
                                ),
                                lastDate: DateTime.now().add(
                                  const Duration(days: 365),
                                ),
                              );
                              if (picked != null) {
                                setState(() => _selectedDate = picked);
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_month_rounded,
                                    size: 16,
                                    color: RxTokens.primaryBlue,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    RxFormatters.formatDateShort(_selectedDate),
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: RxTokens.textDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: RxTokens.textDark,
                            ),
                            tooltip: 'Next Day',
                            onPressed: () {
                              setState(() {
                                _selectedDate = _selectedDate.add(
                                  const Duration(days: 1),
                                );
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Today Shortcut Button
                    if (!isToday)
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: RxTokens.primaryBlue,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                        onPressed: () =>
                            setState(() => _selectedDate = DateTime.now()),
                        child: Text(
                          'Today',
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),

                    if (!isPhone) ...[
                      const Spacer(),
                      _buildCountPill('All ($totalCount)', 'All'),
                      const SizedBox(width: 6),
                      _buildCountPill('Pending ($pendingCount)', 'Pending'),
                      const SizedBox(width: 6),
                      _buildCountPill('Waiting ($waitingCount)', 'Waiting'),
                      const SizedBox(width: 6),
                      _buildCountPill('Done ($doneCount)', 'Done'),
                      const SizedBox(width: 6),
                      _buildCountPill(
                        'Cancelled ($cancelledCount)',
                        'Cancelled',
                      ),
                    ],
                  ],
                ),

                // On Phone: Count Pills placed on dedicated horizontal scroll row
                if (isPhone) ...[
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _buildCountPill('All ($totalCount)', 'All'),
                        const SizedBox(width: 6),
                        _buildCountPill('Pending ($pendingCount)', 'Pending'),
                        const SizedBox(width: 6),
                        _buildCountPill('Waiting ($waitingCount)', 'Waiting'),
                        const SizedBox(width: 6),
                        _buildCountPill('Done ($doneCount)', 'Done'),
                        const SizedBox(width: 6),
                        _buildCountPill(
                          'Cancelled ($cancelledCount)',
                          'Cancelled',
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // ── 2. Content Workspace ──────────────────────────────────────────
          Expanded(
            child: displayVisits.isEmpty
                ? _buildEmptyState(isPast, isFuture)
                : (isDesktop
                      ? _buildTwoPaneLayout(
                          displayVisits,
                          selectedVisit,
                          selectedPatient,
                          doctorVisits,
                        )
                      : _buildSingleListLayout(displayVisits, doctorVisits)),
          ),
        ],
      ),
    );
  }

  Widget _buildCallBellButton(
    BellCallRx? activeBell, {
    bool isCompact = false,
  }) {
    final doctor = ref.read(doctorSessionProvider);
    final isDoctorRinging =
        _isBellDebounced ||
        (activeBell != null &&
            activeBell.isRinging &&
            activeBell.doctorId == doctor.id);
    final isAck =
        activeBell?.status == BellCallStatus.acknowledged &&
        activeBell?.doctorId == doctor.id;

    if (isCompact) {
      if (isDoctorRinging) {
        return IconButton(
          style: IconButton.styleFrom(
            backgroundColor: const Color(0xFFEF4444),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.all(10),
          ),
          icon: const Icon(Icons.stop_circle_rounded, size: 20),
          tooltip: 'Stop Call Bell',
          onPressed: _stopCallBell,
        );
      }
      final bg = isAck ? const Color(0xFFDCFCE7) : RxTokens.softBluePill;
      final fg = isAck ? const Color(0xFF15803D) : RxTokens.primaryBlue;
      return IconButton(
        style: IconButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          padding: const EdgeInsets.all(10),
        ),
        icon: Icon(
          isAck
              ? Icons.check_circle_outline_rounded
              : Icons.notifications_active_rounded,
          size: 20,
        ),
        tooltip: isAck ? 'Desk heard' : 'Call Desk Bell',
        onPressed: _ringCallBell,
      );
    }

    if (isDoctorRinging) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: RxTokens.softBluePill,
              foregroundColor: RxTokens.primaryBlue,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const Icon(
              Icons.notifications_active_rounded,
              size: 18,
              color: Color(0xFFE11D48),
            ),
            label: Text(
              'Ringing...',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            onPressed: null,
          ),
          const SizedBox(width: 6),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const Icon(Icons.stop_circle_rounded, size: 18),
            label: Text(
              'Stop',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            onPressed: _stopCallBell,
          ),
        ],
      );
    }

    String label = isAck ? 'Desk heard' : 'Call Desk';
    Color bgColor = isAck ? const Color(0xFFDCFCE7) : RxTokens.primaryBlue;
    Color fgColor = isAck ? const Color(0xFF15803D) : Colors.white;

    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: bgColor,
        foregroundColor: fgColor,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: Icon(
        isAck
            ? Icons.check_circle_outline_rounded
            : Icons.notifications_active_rounded,
        size: 18,
      ),
      label: Text(
        label,
        style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      onPressed: _ringCallBell,
    );
  }

  Widget _buildCountPill(String label, String filterKey) {
    final isSel = _selectedFilter == filterKey;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = filterKey),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSel ? RxTokens.primaryBlue : Colors.white,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isSel ? null : RxTokens.cardShadow,
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12.5,
            fontWeight: isSel ? FontWeight.w700 : FontWeight.w600,
            color: isSel ? Colors.white : RxTokens.textLabel,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isPast, bool isFuture) {
    String msg = 'No appointments on this date';
    if (isFuture) msg = 'No online bookings scheduled for this date';
    if (isPast) msg = 'No recorded appointments for this past date';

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
            child: const Icon(
              Icons.event_available_rounded,
              size: 48,
              color: RxTokens.textMuted,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            msg,
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: RxTokens.textDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Check-ins and online bookings appear here live.',
            style: GoogleFonts.inter(fontSize: 13.5, color: RxTokens.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildTwoPaneLayout(
    List<VisitRx> visits,
    VisitRx? selected,
    PatientRx? patient,
    List<VisitRx> allDoctorVisits,
  ) {
    return Padding(
      padding: const EdgeInsets.only(left: 36, right: 36, bottom: 28),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left Pane: Appointment Cards List
          Expanded(
            flex: 5,
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: visits.length,
              itemBuilder: (context, idx) {
                final v = visits[idx];
                final isSel = selected?.id == v.id;
                return _DoctorAppointmentCard(
                  visit: v,
                  isSelected: isSel,
                  onTap: () => setState(() => _selectedVisitId = v.id),
                  onStartConsulting: () =>
                      _handleStartConsulting(v, allDoctorVisits),
                  onComplete: () =>
                      ref.read(visitsRepositoryProvider).complete(v.id),
                  onUndo: () =>
                      ref.read(visitsRepositoryProvider).undoComplete(v.id),
                  onConfirm: () => _confirmAppointment(v),
                  onCall: () => _callPatient(v.phone),
                  onCancel: () => _openCancelAppointmentSheet(v),
                );
              },
            ),
          ),
          const SizedBox(width: 24),

          // Right Pane: Patient Quick Preview
          Expanded(
            flex: 6,
            child: selected == null
                ? RxCard(
                    child: Center(
                      child: Text(
                        'Select a patient to preview history',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: RxTokens.textMuted,
                        ),
                      ),
                    ),
                  )
                : RxCard(
                    padding: const EdgeInsets.all(24),
                    child: _PatientPreviewPanel(
                      visit: selected,
                      patient: patient,
                      onNewRx: () =>
                          context.push('/doctor/consultation/${selected.id}'),
                      onOldRx: () => context.push(
                        '/doctor/patients/${selected.patientId}?tab=0',
                      ),
                      onConfirm: () => _confirmAppointment(selected),
                      onCall: () => _callPatient(selected.phone),
                      onCancel: () => _openCancelAppointmentSheet(selected),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSingleListLayout(
    List<VisitRx> visits,
    List<VisitRx> allDoctorVisits,
  ) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: visits.length,
      itemBuilder: (context, idx) {
        final v = visits[idx];
        return _DoctorAppointmentCard(
          visit: v,
          isSelected: false,
          onTap: () {
            // Open full-screen patient preview sheet on mobile
            _showMobilePreviewSheet(v);
          },
          onStartConsulting: () => _handleStartConsulting(v, allDoctorVisits),
          onComplete: () => ref.read(visitsRepositoryProvider).complete(v.id),
          onUndo: () => ref.read(visitsRepositoryProvider).undoComplete(v.id),
          onConfirm: () => _confirmAppointment(v),
          onCall: () => _callPatient(v.phone),
          onCancel: () => _openCancelAppointmentSheet(v),
        );
      },
    );
  }

  void _showMobilePreviewSheet(VisitRx v) {
    final patient = ref
        .read(patientsStreamProvider)
        .value
        ?.where((p) => p.id == v.patientId)
        .firstOrNull;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (ctx, scroll) => SingleChildScrollView(
          controller: scroll,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: _PatientPreviewPanel(
              visit: v,
              patient: patient,
              onNewRx: () {
                Navigator.of(ctx).pop();
                context.push('/doctor/consultation/${v.id}');
              },
              onOldRx: () {
                Navigator.of(ctx).pop();
                context.push('/doctor/patients/${v.patientId}?tab=0');
              },
              onConfirm: () {
                Navigator.of(ctx).pop();
                _confirmAppointment(v);
              },
              onCall: () => _callPatient(v.phone),
              onCancel: () {
                Navigator.of(ctx).pop();
                _openCancelAppointmentSheet(v);
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _DoctorAppointmentCard extends StatelessWidget {
  final VisitRx visit;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onStartConsulting;
  final VoidCallback onComplete;
  final VoidCallback onUndo;
  final VoidCallback? onConfirm;
  final VoidCallback? onCall;
  final VoidCallback? onCancel;

  const _DoctorAppointmentCard({
    required this.visit,
    required this.isSelected,
    required this.onTap,
    required this.onStartConsulting,
    required this.onComplete,
    required this.onUndo,
    this.onConfirm,
    this.onCall,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final isOnline = visit.source == VisitSource.online;
    final isCompleted = visit.status == VisitStatus.completed;
    final isCancelled =
        visit.status == VisitStatus.cancelled ||
        visit.status == VisitStatus.noShow;
    final inConsultation = visit.status == VisitStatus.inConsultation;

    final timeStr = isOnline && visit.slotStart != null
        ? RxFormatters.formatTime(visit.slotStart!)
        : (visit.checkInAt != null
              ? RxFormatters.formatTime(visit.checkInAt!)
              : 'Arrived');

    Color cardBg = Colors.white;
    if (isCompleted || isCancelled) {
      cardBg = const Color(0xFFF8FAFC);
    } else if (isSelected) {
      cardBg = RxTokens.lightBlueBg;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isSelected
              ? RxTokens.primaryBlue
              : (visit.isUrgent
                    ? const Color(0xFFEF4444)
                    : const Color(0xFFE2E8F0)),
          width: isSelected || visit.isUrgent ? 1.5 : 1,
        ),
        boxShadow: RxTokens.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Token + Source + Urgent + Status
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: inConsultation
                            ? const Color(0xFFF3E8FF)
                            : (isSelected
                                  ? RxTokens.primaryBlue
                                  : RxTokens.softBluePill),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '#${visit.tokenNo}',
                        style: GoogleFonts.firaCode(
                          fontWeight: FontWeight.w700,
                          color: inConsultation
                              ? const Color(0xFF7E22CE)
                              : (isSelected
                                    ? Colors.white
                                    : RxTokens.primaryBlue),
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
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
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'URGENT',
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFDC2626),
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    _buildStatusPill(visit.status),
                  ],
                ),
                const SizedBox(height: 12),

                // Patient Info
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: isCompleted
                          ? const Color(0xFFE2E8F0)
                          : (isSelected
                                ? RxTokens.primaryBlue
                                : RxTokens.softBluePill),
                      child: Text(
                        visit.patientName.isNotEmpty
                            ? visit.patientName[0].toUpperCase()
                            : 'P',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: isCompleted
                              ? RxTokens.textMuted
                              : (isSelected
                                    ? Colors.white
                                    : RxTokens.primaryBlue),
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
                              color: isCompleted
                                  ? RxTokens.textMuted
                                  : RxTokens.textDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              if (visit.ageLabel.trim().isNotEmpty)
                                visit.ageLabel.trim(),
                              if (visit.gender.trim().isNotEmpty)
                                (visit.gender.trim().length > 1
                                    ? '${visit.gender.trim()[0].toUpperCase()}${visit.gender.trim().substring(1)}'
                                    : visit.gender.trim().toUpperCase()),
                              if (timeStr.trim().isNotEmpty) timeStr.trim(),
                            ].where((s) => s.isNotEmpty).join(' · '),
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              color: RxTokens.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                if (visit.reason != null && visit.reason!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Reason: ${visit.reason}',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: RxTokens.textLabel,
                      fontStyle: FontStyle.italic,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],

                const SizedBox(height: 14),

                // Action Buttons Wrap (overflow-free on all mobile widths)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (visit.status == VisitStatus.booked) ...[
                      ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF16A34A),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            icon: const Icon(
                              Icons.check_circle_rounded,
                              size: 15,
                            ),
                            label: Text(
                              'Accept',
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: onConfirm,
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: RxTokens.primaryBlue,
                              side: const BorderSide(
                                color: RxTokens.primaryBlue,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            icon: const Icon(Icons.phone_rounded, size: 14),
                            label: Text(
                              'Call',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onPressed: onCall,
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFDC2626),
                              side: const BorderSide(color: Color(0xFFFCA5A5)),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            icon: const Icon(Icons.close_rounded, size: 14),
                            label: Text(
                              'Cancel',
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onPressed: onCancel,
                          ),
                    ] else if (visit.status == VisitStatus.waiting) ...[
                      Row(
                        children: [
                          RxPrimaryButton(
                            label: 'Start consulting',
                            icon: Icons.medical_services_outlined,
                            height: 38,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            onPressed: onStartConsulting,
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(Icons.phone_rounded, size: 18),
                            color: RxTokens.primaryBlue,
                            tooltip: 'Call Patient',
                            onPressed: onCall,
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.cancel_outlined,
                              size: 18,
                            ),
                            color: const Color(0xFFDC2626),
                            tooltip: 'Cancel Appointment',
                            onPressed: onCancel,
                          ),
                        ],
                      ),
                    ] else if (inConsultation) ...[
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF15803D),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(
                          Icons.check_circle_outline_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                        label: Text(
                          'Completed',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        onPressed: onComplete,
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () =>
                            context.push('/doctor/consultation/${visit.id}'),
                        child: Text(
                          'Open Rx',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: RxTokens.primaryBlue,
                          ),
                        ),
                      ),
                    ] else if (isCompleted) ...[
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFEFF6FF),
                          foregroundColor: RxTokens.primaryBlue,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: const BorderSide(color: Color(0xFFBFDBFE)),
                          ),
                        ),
                        icon: const Icon(Icons.description_outlined, size: 14),
                        label: Text(
                          'View Rx',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: () => context.push(
                          '/doctor/patients/${visit.patientId}?tab=0',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Completed',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: RxTokens.textMuted,
                        ),
                      ),
                      TextButton(
                        onPressed: onUndo,
                        child: Text(
                          'Undo',
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: RxTokens.primaryBlue,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusPill(VisitStatus status) {
    switch (status) {
      case VisitStatus.waiting:
        return const RxStatusBadge(
          label: 'Waiting',
          bgColor: Color(0xFFFEF3C7),
          textColor: Color(0xFFB45309),
        );
      case VisitStatus.booked:
        return const RxStatusBadge(
          label: 'Booked',
          bgColor: Color(0xFFEFF6FF),
          textColor: Color(0xFF1D4ED8),
        );
      case VisitStatus.inConsultation:
        return const RxStatusBadge(
          label: 'In Room',
          bgColor: Color(0xFFF3E8FF),
          textColor: Color(0xFF7E22CE),
        );
      case VisitStatus.completed:
        return const RxStatusBadge(
          label: 'Done',
          bgColor: Color(0xFFDCFCE7),
          textColor: Color(0xFF15803D),
        );
      case VisitStatus.cancelled:
        return const RxStatusBadge(
          label: 'Cancelled',
          bgColor: Color(0xFFFEE2E2),
          textColor: Color(0xFFDC2626),
        );
      case VisitStatus.noShow:
        return const RxStatusBadge(
          label: 'No Show',
          bgColor: Color(0xFFF1F5F9),
          textColor: Color(0xFF64748B),
        );
    }
  }
}

class _PatientPreviewPanel extends StatelessWidget {
  final VisitRx visit;
  final PatientRx? patient;
  final VoidCallback onNewRx;
  final VoidCallback onOldRx;
  final VoidCallback? onConfirm;
  final VoidCallback? onCall;
  final VoidCallback? onCancel;

  const _PatientPreviewPanel({
    required this.visit,
    this.patient,
    required this.onNewRx,
    required this.onOldRx,
    this.onConfirm,
    this.onCall,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Patient Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    visit.patientName,
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: RxTokens.textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (visit.ageLabel.trim().isNotEmpty)
                        visit.ageLabel.trim()
                      else if (patient?.ageLabel.trim().isNotEmpty == true)
                        patient!.ageLabel.trim(),
                      if (visit.gender.trim().isNotEmpty)
                        (visit.gender.trim().length > 1
                            ? '${visit.gender.trim()[0].toUpperCase()}${visit.gender.trim().substring(1)}'
                            : visit.gender.trim().toUpperCase())
                      else if (patient != null &&
                          patient!.gender.name.trim().isNotEmpty)
                        '${patient!.gender.name.trim()[0].toUpperCase()}${patient!.gender.name.trim().substring(1)}',
                      RxFormatters.formatPhone(visit.phone).trim(),
                    ].where((s) => s.isNotEmpty).join(' · '),
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: RxTokens.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: RxTokens.softBluePill,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Token #${visit.tokenNo}',
                style: GoogleFonts.firaCode(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: RxTokens.primaryBlue,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Dedicated Booking & Communication Bar for Online appointments
        if (visit.status == VisitStatus.cancelled) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.cancel_rounded,
                  size: 22,
                  color: Color(0xFFDC2626),
                ),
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
                            fontSize: 11.5,
                            color: const Color(0xFFB91C1C),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ] else if (visit.source == VisitSource.online ||
            visit.phone.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: visit.status == VisitStatus.booked
                  ? const Color(0xFFFEF3C7)
                  : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: visit.status == VisitStatus.booked
                    ? const Color(0xFFFDE68A)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  visit.status == VisitStatus.booked
                      ? Icons.hourglass_top_rounded
                      : Icons.verified_rounded,
                  size: 20,
                  color: visit.status == VisitStatus.booked
                      ? const Color(0xFFB45309)
                      : const Color(0xFF16A34A),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        visit.status == VisitStatus.booked
                            ? 'Online Booking Pending Review'
                            : 'Confirmed Visit',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: visit.status == VisitStatus.booked
                              ? const Color(0xFF92400E)
                              : RxTokens.textDark,
                        ),
                      ),
                      if (visit.slotStart != null)
                        Text(
                          'Slot: ${RxFormatters.formatTime(visit.slotStart!)}',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: RxTokens.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (visit.status == VisitStatus.booked &&
                    onConfirm != null) ...[
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: onConfirm,
                    child: const Text(
                      'Accept',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                if (onCall != null) ...[
                  IconButton(
                    icon: const Icon(Icons.phone_rounded, size: 20),
                    color: RxTokens.primaryBlue,
                    tooltip: 'Call Patient',
                    onPressed: onCall,
                  ),
                ],
                if (onCancel != null) ...[
                  IconButton(
                    icon: const Icon(Icons.cancel_outlined, size: 20),
                    color: const Color(0xFFDC2626),
                    tooltip: 'Cancel Appointment',
                    onPressed: onCancel,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Quick Action Buttons (New Rx, Old Rx)
        Row(
          children: [
            Expanded(
              child: RxPrimaryButton(
                label: 'New Rx',
                icon: Icons.edit_note_rounded,
                height: 40,
                onPressed: visit.status == VisitStatus.cancelled
                    ? null
                    : onNewRx,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: RxTokens.inputFill,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(
                  Icons.history_rounded,
                  size: 16,
                  color: RxTokens.textDark,
                ),
                label: Text(
                  'Old Rx',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: RxTokens.textDark,
                  ),
                ),
                onPressed: onOldRx,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Demographics & Clinical Profile
        Text(
          'Clinical Summary',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: RxTokens.textDark,
          ),
        ),
        const SizedBox(height: 10),
        _buildSummaryRow(
          'Reason for visit',
          visit.reason?.isNotEmpty == true ? visit.reason! : 'Consultation',
        ),
        _buildSummaryRow(
          'Blood Group',
          (patient?.bloodGroup != null && patient!.bloodGroup!.isNotEmpty)
              ? patient!.bloodGroup!
              : 'Not recorded',
        ),
        _buildSummaryRow(
          'Allergies',
          (patient?.allergies != null && patient!.allergies!.isNotEmpty)
              ? patient!.allergies!
              : 'No known drug allergies (NKDA)',
        ),
        if (patient?.guardianName != null && patient!.guardianName!.isNotEmpty)
          _buildSummaryRow(
            'Guardian / Attendant',
            '${patient!.guardianName} (${patient!.guardianRelation ?? 'Relative'})',
          ),
      ],
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textMuted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: RxTokens.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Doctor Unavailable Sheet
class _DoctorUnavailableSheet extends ConsumerStatefulWidget {
  final DateTime initialDate;

  const _DoctorUnavailableSheet({required this.initialDate});

  @override
  ConsumerState<_DoctorUnavailableSheet> createState() =>
      _DoctorUnavailableSheetState();
}

class _DoctorUnavailableSheetState
    extends ConsumerState<_DoctorUnavailableSheet> {
  final Set<String> _selectedDates = {};
  bool _closeOnlineBooking = true;
  bool _cancelAppointments = false;
  late TextEditingController _noticeController;

  @override
  void initState() {
    super.initState();
    final todayYMD = widget.initialDate.toIso8601String().split('T')[0];
    _selectedDates.add(todayYMD);

    final doctor = ref.read(doctorSessionProvider);
    _noticeController = TextEditingController(
      text:
          'ILAR Clinic: Dr. ${doctor.name} is not available on {dates}. Please reschedule your appointment. Call +91 95660 24185.',
    );
  }

  @override
  void dispose() {
    _noticeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final doctor = ref.watch(doctorSessionProvider);
    final allVisits = ref.watch(visitsStreamProvider).value ?? [];

    // Filter affected online appointments on selected dates
    final affectedVisits = allVisits.where((v) {
      final docMatches =
          v.doctorId == doctor.id ||
          v.doctorName.toLowerCase().contains(doctor.id);
      final isOnline = v.source == VisitSource.online;
      final isPending =
          v.status == VisitStatus.booked || v.status == VisitStatus.waiting;
      return docMatches &&
          isOnline &&
          isPending &&
          _selectedDates.contains(v.date);
    }).toList();

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            top: 12,
            left: 20,
            right: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.event_busy_rounded,
                      size: 18,
                      color: Color(0xFFD97706),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Schedule Doctor Unavailability',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: RxTokens.textDark,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: RxTokens.textMuted,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 1. Multi-Date Picker Card
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Selected Dates (${_selectedDates.length})',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: RxTokens.textLabel,
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                    label: Text(
                      'Add Date',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () async {
                      final now = DateTime.now();
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: now,
                        firstDate: now,
                        lastDate: now.add(const Duration(days: 90)),
                      );
                      if (picked != null) {
                        final formatted = picked.toIso8601String().split('T')[0];
                        if (!_selectedDates.contains(formatted)) {
                          setState(() => _selectedDates.add(formatted));
                        }
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _selectedDates.map((d) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.calendar_today_rounded,
                            size: 13,
                            color: RxTokens.primaryBlue,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            d,
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: RxTokens.textDark,
                            ),
                          ),
                          if (_selectedDates.length > 1) ...[
                            const SizedBox(width: 4),
                            GestureDetector(
                              onTap: () => setState(() => _selectedDates.remove(d)),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 15,
                                color: RxTokens.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 14),

          // 2. Affected Patients Counter
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.people_outline_rounded,
                  size: 20,
                  color: Color(0xFFB45309),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${affectedVisits.length} online-booked patient(s) affected across selected dates.',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF92400E),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 3. Message Preview
          Text(
            'Patient Notice Preview:',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: RxTokens.textLabel,
            ),
          ),
          const SizedBox(height: 6),
          RxInputContainer(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: TextField(
              controller: _noticeController,
              maxLines: 3,
              style: GoogleFonts.inter(
                fontSize: 13.5,
                color: RxTokens.textDark,
              ),
              decoration: const InputDecoration(border: InputBorder.none),
            ),
          ),
          const SizedBox(height: 14),

          // 4. Switches
          SwitchListTile(
            title: Text(
              'Close online booking for these dates',
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            value: _closeOnlineBooking,
            activeThumbColor: RxTokens.primaryBlue,
            contentPadding: EdgeInsets.zero,
            onChanged: (v) => setState(() => _closeOnlineBooking = v),
          ),
          SwitchListTile(
            title: Text(
              'Cancel these appointments',
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              'Frees slot and cancels with reason "Doctor unavailable"',
              style: GoogleFonts.inter(fontSize: 12, color: RxTokens.textMuted),
            ),
            value: _cancelAppointments,
            activeThumbColor: const Color(0xFFDC2626),
            contentPadding: EdgeInsets.zero,
            onChanged: (v) => setState(() => _cancelAppointments = v),
          ),
          const SizedBox(height: 18),

          // 5. Submit CTA
          SizedBox(
            width: double.infinity,
            child: RxPrimaryButton(
              label: 'Confirm & Mark Unavailable',
              icon: Icons.check_circle_outline_rounded,
              height: 46,
              onPressed: () async {
                final unavailRepo = ref.read(
                  doctorUnavailabilityRepositoryProvider,
                );
                await unavailRepo.markUnavailable(
                  doctorId: doctor.id,
                  doctorName: doctor.name,
                  dates: _selectedDates.toList(),
                  reason: 'Doctor unavailable',
                  closeBooking: _closeOnlineBooking,
                  cancelAppointments: _cancelAppointments,
                );

                if (_cancelAppointments) {
                  final visitsRepo = ref.read(visitsRepositoryProvider);
                  for (final v in affectedVisits) {
                    await visitsRepo.cancel(v.id, 'Doctor unavailable');
                  }
                }

                if (context.mounted) {
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Dates marked as unavailable'),
                    ),
                  );
                }
              },
            ),
          ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CancelAppointmentSheet extends ConsumerStatefulWidget {
  final VisitRx visit;

  const _CancelAppointmentSheet({required this.visit});

  @override
  ConsumerState<_CancelAppointmentSheet> createState() =>
      _CancelAppointmentSheetState();
}

class _CancelAppointmentSheetState
    extends ConsumerState<_CancelAppointmentSheet> {
  String _selectedReason = 'Doctor unavailable';
  late TextEditingController _messageController;
  final List<String> _commonReasons = [
    'Doctor unavailable',
    'Doctor medical emergency',
    'Please reschedule to tomorrow',
    'Clinic closed / Maintenance',
    'Custom reason',
  ];

  @override
  void initState() {
    super.initState();
    final doctor = ref.read(doctorSessionProvider);
    final slotText = widget.visit.slotStart != null
        ? ' at ${RxFormatters.formatTime(widget.visit.slotStart!)}'
        : '';
    _messageController = TextEditingController(
      text:
          'Dear ${widget.visit.patientName}, your appointment with Dr. ${doctor.name} on ${widget.visit.date}$slotText has been cancelled (Doctor unavailable). Please call ILAR Clinic at +91 95660 24185 or use the app to reschedule.',
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  void _onReasonChanged(String reason) {
    setState(() {
      _selectedReason = reason;
      final doctor = ref.read(doctorSessionProvider);
      final slotText = widget.visit.slotStart != null
          ? ' at ${RxFormatters.formatTime(widget.visit.slotStart!)}'
          : '';
      if (reason == 'Please reschedule to tomorrow') {
        _messageController.text =
            'Dear ${widget.visit.patientName}, Dr. ${doctor.name} requests you to please reschedule your appointment to tomorrow. Please call ILAR Clinic at +91 95660 24185 or pick a new slot in the app.';
      } else {
        _messageController.text =
            'Dear ${widget.visit.patientName}, your appointment with Dr. ${doctor.name} on ${widget.visit.date}$slotText has been cancelled ($reason). Please call +91 95660 24185 or use the ILAR Clinic app to reschedule.';
      }
    });
  }

  Future<void> _sendWhatsApp() async {
    var digits = widget.visit.phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 10) digits = '91$digits';
    final uri = Uri.parse(
      'https://wa.me/$digits?text=${Uri.encodeComponent(_messageController.text)}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _confirmCancel() async {
    final reason = _selectedReason == 'Custom reason'
        ? _messageController.text
        : _selectedReason;
    final doc = ref.read(doctorSessionProvider);

    await CenterLoadingOverlay.run(
      context,
      () => BookingDecisionHelper.rejectBooking(
        ref,
        visitId: widget.visit.id,
        appointmentId: widget.visit.appointmentId,
        patientPhone: widget.visit.phone,
        patientName: widget.visit.patientName,
        doctorId: doc.id,
        visitDate: widget.visit.date,
        slotStart: widget.visit.slotStart,
        reason: reason,
        cancelVisit: () =>
            ref.read(visitsRepositoryProvider).cancel(widget.visit.id, reason),
      ),
      message: 'Cancelling appointment...',
    );

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Appointment cancelled for ${widget.visit.patientName}',
          ),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        top: 24,
        left: 24,
        right: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Cancel & Reschedule Notice',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: RxTokens.textDark,
                ),
              ),
              IconButton(
                icon: const Icon(
                  Icons.close_rounded,
                  color: RxTokens.textMuted,
                ),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.person_rounded,
                  size: 20,
                  color: Color(0xFFDC2626),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${widget.visit.patientName} · ${widget.visit.phone}',
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF991B1B),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Cancellation Reason:',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: RxTokens.textLabel,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: _commonReasons.map((r) {
              final isSel = _selectedReason == r;
              return ChoiceChip(
                label: Text(r),
                selected: isSel,
                onSelected: (_) => _onReasonChanged(r),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Text(
            'WhatsApp Message Preview:',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: RxTokens.textLabel,
            ),
          ),
          const SizedBox(height: 6),
          RxInputContainer(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: TextField(
              controller: _messageController,
              maxLines: 3,
              style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textDark),
              decoration: const InputDecoration(border: InputBorder.none),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF16A34A),
                    side: const BorderSide(color: Color(0xFFBBF7D0)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.chat_rounded, size: 18),
                  label: const Text(
                    'WhatsApp',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onPressed: _sendWhatsApp,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.cancel_rounded, size: 18),
              label: const Text(
                'Confirm Cancellation in System',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              onPressed: _confirmCancel,
            ),
          ),
        ],
      ),
    );
  }
}
