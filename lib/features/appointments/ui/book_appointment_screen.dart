import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lottie/lottie.dart';

import '../../../shared/widgets/center_loading_overlay.dart';
import '../../../core/models/appointment_model.dart';
import '../../../core/models/doctor_model.dart';
import '../../../core/models/notification_model.dart';
import '../../../core/providers/appointments_provider.dart';
import '../../../core/providers/doctors_schedule_provider.dart';
import '../../../core/providers/notifications_provider.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/providers/session_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../doctor/data/models/doctor_unavailability_rx.dart';
import '../../../doctor/providers/doctor_providers.dart';
import '../../../shared/widgets/initials_avatar.dart';
import '../../../shared/widgets/primary_button.dart';
import 'appointment_confirmed_screen.dart';

/// 5-Step Book Appointment screen accurately matching reference UI.
class BookAppointmentScreen extends ConsumerStatefulWidget {
  final String? initialDoctorId;

  const BookAppointmentScreen({super.key, this.initialDoctorId});

  @override
  ConsumerState<BookAppointmentScreen> createState() =>
      _BookAppointmentScreenState();
}

class _BookAppointmentScreenState extends ConsumerState<BookAppointmentScreen> {
  Doctor? _selectedDoctor;
  DoctorSession? _selectedSession;
  DateTime? _selectedDate;
  String? _selectedTimeSlot;
  final _reasonController = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialDoctorId != null) {
      final liveDoctors = ref.read(liveDoctorsProvider);
      final matched = liveDoctors.where((d) => d.id == widget.initialDoctorId);
      if (matched.isNotEmpty) {
        _selectedDoctor = matched.first;
        if (_selectedDoctor!.schedule.isNotEmpty &&
            !_selectedDoctor!.schedule.first.temporarilyUnavailable) {
          _selectedSession = _selectedDoctor!.schedule.first;
        }
      }
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  bool get _canSubmit =>
      _selectedDoctor != null &&
      _selectedSession != null &&
      _selectedDate != null &&
      _selectedTimeSlot != null &&
      !_isLoading;

  List<DateTime> _generateUpcomingDates() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // Same-day cutoff: Current date is only bookable before 2:00 PM (14:00)
    final startOffset = now.hour < 14 ? 0 : 1;
    return List.generate(
      21,
      (index) => today.add(Duration(days: index + startOffset)),
    );
  }

  bool _isDateAvailable(DateTime date, [Set<String>? blockedDates]) {
    if (_selectedSession == null) return false;
    final dateYMD = DateFormat('yyyy-MM-dd').format(date);
    if (blockedDates != null && blockedDates.contains(dateYMD)) {
      return false;
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isToday =
        date.year == today.year &&
        date.month == today.month &&
        date.day == today.day;

    // After 2 PM, same-day appointment cannot be booked
    if (isToday && now.hour >= 14) return false;

    return _selectedSession!.weekdays.contains(date.weekday);
  }

  /// Filters out slots that have already passed if the selected date is today
  List<String> _getFilteredSlots(List<String> slots) {
    if (_selectedDate == null) return slots;
    final now = DateTime.now();
    final isToday =
        _selectedDate!.year == now.year &&
        _selectedDate!.month == now.month &&
        _selectedDate!.day == now.day;

    if (!isToday) return slots;

    final timeFormat = DateFormat('h:mm a');
    return slots.where((slot) {
      try {
        final parsed = timeFormat.parse(slot);
        final slotTime = DateTime(
          now.year,
          now.month,
          now.day,
          parsed.hour,
          parsed.minute,
        );
        // Must be in future (at least 15 min from current time)
        return slotTime.isAfter(now.add(const Duration(minutes: 15)));
      } catch (_) {
        return true;
      }
    }).toList();
  }

  Future<void> _onConfirmBooking() async {
    if (!_canSubmit) return;

    setState(() => _isLoading = true);
    final appointment = await CenterLoadingOverlay.run<Appointment>(context, () async {
      await Future.delayed(const Duration(milliseconds: 600));

      final user = ref.read(userProvider);
      final session = ref.read(sessionProvider);
      final bookingRef = ref
          .read(appointmentsProvider.notifier)
          .generateNextBookingRef();

      // Parse time string e.g. "10:30 AM"
      final timeFormat = DateFormat('h:mm a');
      final parsedTime = timeFormat.parse(_selectedTimeSlot!);
      final appointmentDateTime = DateTime(
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
        parsedTime.hour,
        parsedTime.minute,
      );

      final appointment = Appointment(
        id: 'apt_${DateTime.now().millisecondsSinceEpoch}',
        bookingRef: bookingRef,
        doctor: _selectedDoctor!,
        dateTime: appointmentDateTime,
        locationName: _selectedSession!.locationName,
        locationAddress: _selectedSession!.address,
        mapUrl: _selectedSession!.mapUrl,
        reasonForVisit: _reasonController.text.trim().isEmpty
            ? null
            : _reasonController.text.trim(),
        status: AppointmentStatus.pending,
        patientName: user.fullName.isNotEmpty
            ? user.fullName
            : (session.name.isNotEmpty ? session.name : 'Patient'),
        patientPhone: session.phone,
      );

      ref.read(appointmentsProvider.notifier).addAppointment(appointment);

      // Add notification for pending approval
      ref
          .read(notificationsProvider.notifier)
          .addNotification(
            NotificationItem(
              id: 'notif_${DateTime.now().millisecondsSinceEpoch}',
              title: 'Appointment Request Submitted ($bookingRef)',
              message:
                  'Your visit request with ${_selectedDoctor!.name} for ${DateFormat('EEE, d MMM · h:mm a').format(appointmentDateTime)} is pending confirmation. ILAR Clinic will review and confirm shortly.',
              timestamp: DateTime.now(),
              type: NotificationType.appointment,
            ),
          );
      return appointment;
    }, message: 'Booking appointment...');

    if (!mounted) return;
    setState(() => _isLoading = false);

    // Play full-screen Lottie transition
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        pageBuilder: (context, anim, _) => _LottieTransitionOverlay(
          onComplete: () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) =>
                    AppointmentConfirmedScreen(appointment: appointment),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final liveDoctors = ref.watch(liveDoctorsProvider);
    // Keep _selectedDoctor synced with live schedule updates
    if (_selectedDoctor != null) {
      final updated = liveDoctors.where((d) => d.id == _selectedDoctor!.id);
      if (updated.isNotEmpty) {
        _selectedDoctor = updated.first;
        if (_selectedSession != null) {
          final updatedSess = _selectedDoctor!.schedule.where(
            (s) => s.id == _selectedSession!.id,
          );
          _selectedSession = updatedSess.isNotEmpty ? updatedSess.first : null;
        } else if (_selectedDoctor!.schedule.isNotEmpty) {
          final firstAvailable = _selectedDoctor!.schedule.where(
            (s) => !s.temporarilyUnavailable,
          );
          if (firstAvailable.isNotEmpty) {
            _selectedSession = firstAvailable.first;
          }
        }
      }
    }

    final upcomingDates = _generateUpcomingDates();
    final unavailableList = _selectedDoctor != null
        ? ref
                  .watch(
                    doctorUnavailabilityByDocIdProvider(_selectedDoctor!.id),
                  )
                  .value ??
              []
        : <DoctorUnavailabilityRx>[];
    final blockedDateStrings = unavailableList
        .where((u) => u.closeBooking)
        .map((u) => u.date)
        .toSet();

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: AppColors.textDark,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text('Book Appointment', style: AppTextStyles.titleMedium),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Step 1: Select Doctor ─────────────────────────────────
                  _buildStepHeader(
                    stepNumber: 1,
                    title: 'Select Doctor',
                    isComplete: _selectedDoctor != null,
                  ),
                  const SizedBox(height: 10),
                  ...liveDoctors.map((doc) => _buildDoctorCard(doc)),

                  const SizedBox(height: 22),

                  // ── Step 2: Select Clinic Location ────────────────────────
                  if (_selectedDoctor != null) ...[
                    _buildStepHeader(
                      stepNumber: 2,
                      title: 'Select Clinic Location',
                      isComplete: _selectedSession != null,
                    ),
                    const SizedBox(height: 10),
                    if (_selectedDoctor!.schedule.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.info_outline_rounded,
                              size: 18,
                              color: AppColors.textMuted,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${_selectedDoctor!.name} has not configured any clinics yet. Please check back later.',
                                style: AppTextStyles.caption.copyWith(
                                  fontSize: 12.5,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ..._selectedDoctor!.schedule.map(
                        (session) => _buildLocationCard(session),
                      ),
                    const SizedBox(height: 22),
                  ],

                  // ── Step 3: Select Date ───────────────────────────────────
                  if (_selectedSession != null) ...[
                    _buildStepHeader(
                      stepNumber: 3,
                      title: 'Select Date',
                      isComplete: _selectedDate != null,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Only open clinic days at ${_selectedSession!.locationName} are selectable',
                      style: AppTextStyles.caption.copyWith(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 80,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: upcomingDates.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final date = upcomingDates[index];
                          final isAvailable = _isDateAvailable(
                            date,
                            blockedDateStrings,
                          );
                          final isSelected =
                              _selectedDate != null &&
                              _selectedDate!.year == date.year &&
                              _selectedDate!.month == date.month &&
                              _selectedDate!.day == date.day;

                          return _buildDateChip(
                            date: date,
                            isSelected: isSelected,
                            isAvailable: isAvailable,
                            onTap: () {
                              if (isAvailable) {
                                setState(() {
                                  _selectedDate = date;
                                  _selectedTimeSlot = null; // reset slot
                                });
                              }
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 22),
                  ],

                  // ── Step 4: Select Time Slot ──────────────────────────────
                  if (_selectedDate != null && _selectedSession != null) ...[
                    _buildStepHeader(
                      stepNumber: 4,
                      title: 'Select Time Slot',
                      isComplete: _selectedTimeSlot != null,
                    ),
                    const SizedBox(height: 12),
                    ..._selectedSession!.slotGroups.map(
                      (group) => _buildTimeSlotGroup(group),
                    ),
                    const SizedBox(height: 22),
                  ],

                  // ── Step 5: Reason for Visit (Optional) ───────────────────
                  if (_selectedTimeSlot != null) ...[
                    Row(
                      children: [
                        Text(
                          '5. Reason for Visit',
                          style: AppTextStyles.titleSmall,
                        ),
                        const SizedBox(width: 6),
                        Text('(optional)', style: AppTextStyles.caption),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: TextField(
                        controller: _reasonController,
                        maxLines: 3,
                        maxLength: 150,
                        style: AppTextStyles.body,
                        decoration: InputDecoration(
                          hintText: 'e.g. Knee pain follow-up or initial consultation',
                          hintStyle: AppTextStyles.caption.copyWith(
                            fontSize: 13,
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.all(14),
                          counterText: '',
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // ── Amber Note Banner (from reference UI) ─────────────────
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.noteBannerBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.noteBannerIcon.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: AppColors.noteBannerIcon,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Note: Appointment bookings are subject to doctor\'s availability and clinic emergencies.',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: AppColors.noteBannerText,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),

          // ── Pinned Bottom CTA ─────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: PrimaryButton(
                label: 'Confirm & Book Appointment →',
                onPressed: _canSubmit ? _onConfirmBooking : null,
                isLoading: _isLoading,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepHeader({
    required int stepNumber,
    required String title,
    required bool isComplete,
  }) {
    return Row(
      children: [
        Flexible(
          child: Text(
            '$stepNumber. $title',
            style: GoogleFonts.inter(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (isComplete) ...[
          const SizedBox(width: 6),
          const Icon(
            Icons.check_circle_rounded,
            size: 18,
            color: Color(0xFF22C55E),
          ),
        ],
      ],
    );
  }

  Widget _buildDoctorCard(Doctor doc) {
    final isSelected = _selectedDoctor?.id == doc.id;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedDoctor = doc;
          // Preselect first available session if current is null or invalid
          if (doc.schedule.isEmpty) {
            _selectedSession = null;
          } else if (_selectedSession == null ||
              !doc.schedule.any((s) => s.id == _selectedSession!.id)) {
            final firstAvailable = doc.schedule.firstWhere(
              (s) => !s.temporarilyUnavailable,
              orElse: () => doc.schedule.first,
            );
            _selectedSession = firstAvailable.temporarilyUnavailable
                ? null
                : firstAvailable;
          }
          _selectedDate = null;
          _selectedTimeSlot = null;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.cardBorder,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            InitialsAvatar.forDoctor(doc.initials, size: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(doc.name, style: AppTextStyles.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    doc.specialtySubtitle,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? AppColors.primary : AppColors.textMuted,
                  width: 2,
                ),
                color: isSelected ? AppColors.primary : Colors.transparent,
              ),
              child: isSelected
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocationCard(DoctorSession session) {
    final isSelected = _selectedSession?.id == session.id;
    final isUnavailable = session.temporarilyUnavailable;

    return GestureDetector(
      onTap: isUnavailable
          ? null
          : () {
              setState(() {
                _selectedSession = session;
                _selectedDate = null;
                _selectedTimeSlot = null;
              });
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isUnavailable
              ? Colors.white.withValues(alpha: 0.6)
              : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : (isUnavailable
                      ? AppColors.cardBorder.withValues(alpha: 0.5)
                      : AppColors.cardBorder),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.location_on_rounded,
                  size: 20,
                  color: isUnavailable
                      ? Colors.grey
                      : (isSelected ? AppColors.primary : AppColors.textMuted),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session.locationName,
                        style: AppTextStyles.titleSmall.copyWith(
                          fontSize: 14,
                          color: isUnavailable
                              ? AppColors.textMuted
                              : AppColors.textDark,
                        ),
                      ),
                      if (session.mapUrl.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Google Maps directions available',
                          style: AppTextStyles.caption.copyWith(
                            fontSize: 11.5,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ] else if (session.address.isNotEmpty &&
                          session.address != session.locationName &&
                          !session.address.startsWith('http')) ...[
                        const SizedBox(height: 2),
                        Text(
                          session.address,
                          style: AppTextStyles.caption.copyWith(
                            fontSize: 11.5,
                            color: AppColors.textMuted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                if (isUnavailable)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.tagUnavailableBg,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Unavailable',
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.tagUnavailableText,
                      ),
                    ),
                  )
                else
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.textMuted,
                        width: 2,
                      ),
                      color: isSelected
                          ? AppColors.primary
                          : Colors.transparent,
                    ),
                    child: isSelected
                        ? const Icon(Icons.check, size: 12, color: Colors.white)
                        : null,
                  ),
              ],
            ),
            if (isSelected && !isUnavailable) ...[
              const SizedBox(height: 10),
              Divider(
                height: 1,
                color: AppColors.divider.withValues(alpha: 0.6),
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.calendar_today_rounded,
                      size: 13,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      session.daysLabel,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.access_time_rounded,
                      size: 13,
                      color: AppColors.secondary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      session.timeLabel,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textDark,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDateChip({
    required DateTime date,
    required bool isSelected,
    required bool isAvailable,
    required VoidCallback onTap,
  }) {
    final weekdayStr = DateFormat('EEE').format(date);
    final dayNum = date.day.toString();
    final monthStr = DateFormat('MMM').format(date);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 54,
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary
              : (isAvailable ? Colors.white : const Color(0xFFF1F4F9)),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : (isAvailable ? AppColors.cardBorder : Colors.transparent),
            width: 1.5,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Opacity(
          opacity: isAvailable ? 1.0 : 0.4,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                weekdayStr,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: isSelected ? Colors.white70 : AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                dayNum,
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: isSelected ? Colors.white : AppColors.textDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                monthStr,
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white70 : AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimeSlotGroup(TimeSlotGroup group) {
    final availableSlots = _getFilteredSlots(group.slots);
    if (availableSlots.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                group.isMorning
                    ? Icons.wb_sunny_rounded
                    : Icons.wb_cloudy_rounded,
                size: 16,
                color: group.isMorning
                    ? const Color(0xFFF59E0B)
                    : AppColors.secondary,
              ),
              const SizedBox(width: 8),
              Text(
                group.title,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  '(${group.timeRange})',
                  style: AppTextStyles.caption.copyWith(fontSize: 11.5),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: availableSlots.map((slot) {
              final isSelected = _selectedTimeSlot == slot;
              return GestureDetector(
                onTap: () => setState(() => _selectedTimeSlot = slot),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.primary : AppColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.primary.withValues(alpha: 0.1),
                    ),
                  ),
                  child: Text(
                    slot,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected ? Colors.white : AppColors.textDark,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

/// Full-screen Lottie transition animation overlay using pagetopagetransition.json
class _LottieTransitionOverlay extends StatefulWidget {
  final VoidCallback onComplete;

  const _LottieTransitionOverlay({required this.onComplete});

  @override
  State<_LottieTransitionOverlay> createState() =>
      _LottieTransitionOverlayState();
}

class _LottieTransitionOverlayState extends State<_LottieTransitionOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _ctrl.forward().then((_) {
      widget.onComplete();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Lottie.asset(
          'assets/lottie/pagetopagetransition.json',
          controller: _ctrl,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
        ),
      ),
    );
  }
}
