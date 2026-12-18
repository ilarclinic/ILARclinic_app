import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/appointment_model.dart';
import '../../../core/models/notification_item_rx.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/providers/appointments_provider.dart';
import '../../../core/providers/follow_ups_provider.dart';
import '../../../core/providers/live_notifications_provider.dart';
import '../../../core/providers/session_provider.dart';
import '../../../core/routing/notification_route_resolver.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Full-Page Dedicated Dual-Section Notification Hub for Patient, Doctor, and Receptionist.
/// 
/// Section 0: "Appointments & Follow-ups" Hub
///  - Pending Bookings with in-app Accept & Confirm / Reject actions (Staff)
///  - Upcoming Clinical Follow-Ups from prescriptions (Doctor, Receptionist, Patient)
///  - Automated Reminder Timeline (24h, 12h, 3h, 30m)
/// 
/// Section 1: "Notifications & Activity" Hub
///  - Category filter chips (All, Unread, Reports, Rx, Bills, Staff Alerts)
///  - Interactive notification cards with strict role-safe navigation
///  - Mark all read action
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  int _selectedSection = 0; // 0 = Appointments & Follow-ups, 1 = Notifications & Activity
  String _selectedFilter = 'All';

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final allNotifications =
        ref.watch(liveNotificationsStreamProvider).valueOrNull ?? [];
    final allAppointments = ref.watch(appointmentsProvider);
    final followUpsAsync = ref.watch(followUpsStreamProvider);
    final followUpsList = followUpsAsync.valueOrNull ?? [];
    final isMuted = NotificationService().isMuted;

    String currentRole = 'patient';
    String currentId = session.phone;
    if (session.isDoctor) {
      currentRole = 'doctor';
      currentId = session.uid;
    } else if (session.isReceptionist) {
      currentRole = 'receptionist';
      currentId = 'receptionist';
    }

    final isStaff = session.isDoctor || session.isReceptionist || session.isAdmin;

    // Filter pending appointments for staff action section
    final pendingApts = allAppointments
        .where((a) => a.status == AppointmentStatus.pending)
        .toList()
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

    // Filter confirmed upcoming appointments
    final upcomingApts = allAppointments
        .where((a) =>
            a.status == AppointmentStatus.confirmed &&
            a.dateTime.isAfter(DateTime.now().subtract(const Duration(hours: 1))))
        .toList()
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

    // Filter follow-ups relevant to current user
    final relevantFollowUps = followUpsList.where((fu) {
      if (session.isDoctor) {
        // Doctor sees follow-ups assigned to them (or all if docId not set)
        final docId = fu['doctorId'] as String? ?? '';
        return docId.isEmpty || docId == session.uid || docId == 'ramprasath';
      } else if (session.isReceptionist || session.isAdmin) {
        // Receptionist and Admin see all clinic follow-ups
        return true;
      } else {
        // Patient only sees their own follow-ups
        final ptPhone = fu['patientPhone'] as String? ?? '';
        final cleanPhone = ptPhone.replaceAll(RegExp(r'[^0-9]'), '');
        final cleanUserPhone = session.phone.replaceAll(RegExp(r'[^0-9]'), '');
        return cleanPhone.isNotEmpty && cleanPhone.endsWith(cleanUserPhone.length >= 10 ? cleanUserPhone.substring(cleanUserPhone.length - 10) : cleanUserPhone);
      }
    }).toList();

    // Filter general notifications
    final unreadNotifs = allNotifications.where((n) => !n.isRead).toList();
    final filteredNotifs = allNotifications.where((n) {
      if (_selectedFilter == 'Unread') return !n.isRead;
      if (_selectedFilter == 'Appointments') {
        return n.type.startsWith('booking') || n.type.contains('follow_up');
      }
      if (_selectedFilter == 'Rx') return n.type == 'rx_issued';
      if (_selectedFilter == 'Bills') return n.type.startsWith('bill');
      if (_selectedFilter == 'Staff Alerts') {
        return n.type == 'bell_call' ||
            n.type == 'walk_in_added' ||
            n.type == 'patient_registered_online' ||
            n.type == 'doctor_unavailable';
      }
      return true;
    }).toList();

    final actionBadgeCount = pendingApts.length + relevantFollowUps.length;

    // ── Dedicated Ultra-Minimal Mobile UI for Patients ────────────────────────
    if (!isStaff) {
      final patientNotifications = allNotifications.where((n) {
        if (n.recipientRole == 'doctor' ||
            n.recipientRole == 'receptionist' ||
            n.recipientRole == 'all_staff') {
          return false;
        }
        return true;
      }).toList();
      final patientUnreadNotifs = patientNotifications.where((n) => !n.isRead).toList();

      return _buildMinimalPatientNotifications(
        context: context,
        ref: ref,
        session: session,
        allNotifications: patientNotifications,
        unreadNotifs: patientUnreadNotifs,
        followUps: relevantFollowUps,
      );
    }

    return Scaffold(
      backgroundColor: context.isDarkMode ? context.canvasBg : AppColors.surface,
      appBar: AppBar(
        backgroundColor: context.cardBg,
        elevation: 0.5,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: context.textPrimary,
          tooltip: 'Back',
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else if (session.isReceptionist) {
              context.go('/receptionist/queue');
            } else if (session.isDoctor) {
              context.go('/doctor/appointments');
            } else {
              context.go('/home');
            }
          },
        ),
        title: Text(
          session.isReceptionist
              ? 'Reception Notifications'
              : (session.isDoctor ? 'Doctor Hub & Alerts' : 'Notifications & Reminders'),
          style: AppTextStyles.titleMedium.copyWith(
            fontWeight: FontWeight.w700,
            color: const Color(0xFF0F172A),
          ),
        ),
        centerTitle: false,
        actions: [
          // Staff Mute / Unmute Toggle
          if (isStaff)
            IconButton(
              icon: Icon(
                isMuted
                    ? Icons.notifications_off_rounded
                    : Icons.notifications_rounded,
                color: isMuted ? const Color(0xFFDC2626) : const Color(0xFF034DA2),
                size: 20,
              ),
              tooltip: isMuted ? 'Unmute Alerts' : 'Mute Alerts',
              onPressed: () {
                setState(() {
                  NotificationService().toggleMute(!isMuted);
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      !isMuted
                          ? 'Alerts muted temporarily.'
                          : 'Alerts unmuted.',
                    ),
                    duration: const Duration(seconds: 1),
                  ),
                );
              },
            ),

          if (_selectedSection == 1 && unreadNotifs.isNotEmpty)
            TextButton(
              onPressed: () {
                ref.read(notificationsRepositoryProvider).markAllAsRead(
                      role: currentRole,
                      recipientId: currentId,
                    );
              },
              child: Text(
                'Mark all read',
                style: AppTextStyles.captionBold.copyWith(
                  color: AppColors.primary,
                ),
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Dual Section Segmented Controller ────────────────────────────
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              padding: const EdgeInsets.all(4),
              child: Row(
                children: [
                  Expanded(
                    child: _SectionTabButton(
                      title: isStaff ? 'Requests' : 'Appointments',
                      icon: Icons.calendar_today_rounded,
                      badgeCount: actionBadgeCount,
                      badgeColor: pendingApts.isNotEmpty
                          ? const Color(0xFFDC2626)
                          : const Color(0xFF0284C7),
                      isSelected: _selectedSection == 0,
                      onTap: () => setState(() => _selectedSection = 0),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _SectionTabButton(
                      title: 'Alerts',
                      icon: Icons.notifications_rounded,
                      badgeCount: unreadNotifs.length,
                      badgeColor: const Color(0xFF034DA2),
                      isSelected: _selectedSection == 1,
                      onTap: () => setState(() => _selectedSection = 1),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          // ── Section 0: Appointments, Follow-ups & Reminders Hub ─────────
          if (_selectedSection == 0)
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                children: [
                  // A. Pending Bookings (Accept / Reject) for Staff
                  if (isStaff) ...[
                    _buildSectionHeader(
                      title: 'Pending Booking Requests',
                      count: pendingApts.length,
                      icon: Icons.pending_actions_rounded,
                      color: const Color(0xFFD97706),
                      caption: 'Review and confirm or decline incoming patient appointments',
                    ),
                    const SizedBox(height: 10),
                    if (pendingApts.isEmpty)
                      _buildEmptyCard(
                        icon: Icons.check_circle_outline_rounded,
                        color: const Color(0xFF16A34A),
                        title: 'All appointments handled',
                        message: 'There are no pending booking requests awaiting confirmation.',
                      )
                    else
                      ...pendingApts.map(
                        (apt) => _PendingAppointmentActionCard(
                          appointment: apt,
                          onAccept: () => _handleAccept(apt),
                          onReject: () => _handleReject(apt),
                        ),
                      ),
                    const SizedBox(height: 20),
                  ],

                  // B. Upcoming Clinical Follow-Ups from finalized Rx
                  _buildSectionHeader(
                    title: session.isDoctor
                        ? 'Upcoming Patient Follow-Ups'
                        : (isStaff ? 'Clinic Patient Follow-Ups' : 'My Follow-Up Dates'),
                    count: relevantFollowUps.length,
                    icon: Icons.medical_services_rounded,
                    color: const Color(0xFF0284C7),
                    caption: 'Prescription-recommended return visits scheduled with the doctor',
                  ),
                  const SizedBox(height: 10),
                  if (relevantFollowUps.isEmpty)
                    _buildEmptyCard(
                      icon: Icons.event_available_rounded,
                      color: const Color(0xFF64748B),
                      title: 'No upcoming follow-ups due',
                      message: session.isDoctor
                          ? 'No patients have prescription follow-ups due soon.'
                          : 'You do not have any scheduled follow-up consultations.',
                    )
                  else
                    ...relevantFollowUps.map(
                      (fu) => _FollowUpCard(
                        followUp: fu,
                        isDoctor: session.isDoctor,
                        isStaff: isStaff,
                        onCall: () => _callPatient(fu['patientPhone'] as String? ?? ''),
                        onOpenPatient: () {
                          final phone = fu['patientPhone'] as String? ?? '';
                          if (session.isDoctor && phone.isNotEmpty) {
                            context.push('/doctor/patients/$phone');
                          } else if (session.isReceptionist) {
                            context.go('/receptionist/queue');
                          }
                        },
                      ),
                    ),
                  const SizedBox(height: 20),

                  // C. Automated Reminder Timeline & Status
                  _buildSectionHeader(
                    title: 'Appointment Reminders & Timing',
                    count: upcomingApts.length,
                    icon: Icons.alarm_rounded,
                    color: const Color(0xFF7C3AED),
                    caption: 'Automated 24h, 12h, 3h, and 30m alerts sent to patients and clinic',
                  ),
                  const SizedBox(height: 10),
                  _ReminderScheduleInfoCard(
                    upcomingCount: upcomingApts.length,
                    upcomingAppointments: upcomingApts.take(3).toList(),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),

          // ── Section 1: Notifications & Activity Feed ─────────────────────
          if (_selectedSection == 1) ...[
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildFilterChip('All'),
                    const SizedBox(width: 6),
                    _buildFilterChip('Unread', count: unreadNotifs.length),
                    const SizedBox(width: 6),
                    _buildFilterChip('Appointments'),
                    const SizedBox(width: 6),
                    _buildFilterChip('Rx'),
                    const SizedBox(width: 6),
                    _buildFilterChip('Bills'),
                    if (isStaff) ...[
                      const SizedBox(width: 6),
                      _buildFilterChip('Staff Alerts'),
                    ],
                  ],
                ),
              ),
            ),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),

            Expanded(
              child: filteredNotifs.isEmpty
                  ? _buildEmptyState()
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      itemCount: filteredNotifs.length,
                      itemBuilder: (context, index) {
                        final item = filteredNotifs[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _NotificationTile(
                            item: item,
                            currentRole: currentRole,
                            onTap: () =>
                                _handleNotificationTap(item, currentRole),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required int count,
    required IconData icon,
    required Color color,
    String? caption,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Text(
                title.toUpperCase(),
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: const Color(0xFF64748B),
                ),
              ),
            ],
          ),
          if (count > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: GoogleFonts.inter(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyCard({
    required IconData icon,
    required Color color,
    required String title,
    required String message,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, {int? count}) {
    final isSel = _selectedFilter == label;
    final displayLabel = (count != null && count > 0) ? '$label ($count)' : label;

    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSel ? const Color(0xFF034DA2) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSel ? const Color(0xFF034DA2) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          displayLabel,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
            color: isSel ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.notifications_none_rounded,
              size: 56,
              color: AppColors.textMuted.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 14),
            Text(
              'No notifications in this view',
              style: AppTextStyles.subtitle,
            ),
            const SizedBox(height: 4),
            Text(
              'All clinic alerts and activity feeds are up to date.',
              style: AppTextStyles.caption,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleAccept(Appointment apt) async {
    try {
      await ref.read(appointmentsProvider.notifier).confirmAppointment(apt.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Appointment ${apt.bookingRef} confirmed for ${apt.patientName}',
            ),
            backgroundColor: const Color(0xFF16A34A),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error confirming appointment: $e');
    }
  }

  Future<void> _handleReject(Appointment apt) async {
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _QuickRejectSheet(appointment: apt),
    );

    if (reason != null && reason.trim().isNotEmpty) {
      await ref.read(appointmentsProvider.notifier).rejectAppointmentByDoctor(
            apt.id,
            reason: reason.trim(),
            patientPhone: apt.patientPhone,
            doctorId: apt.doctor.id,
            appointmentDateTime: apt.dateTime,
            bookingRef: apt.bookingRef,
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Booking ${apt.bookingRef} cancelled. Patient notified.',
            ),
            backgroundColor: const Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _callPatient(String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleanPhone.isEmpty) return;
    final uri = Uri.parse('tel:$cleanPhone');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Cannot initiate call to $cleanPhone')),
          );
        }
      }
    } catch (e) {
      debugPrint('Call error: $e');
    }
  }

  void _handleNotificationTap(NotificationItemRx item, String currentRole) {
    ref.read(notificationsRepositoryProvider).markAsRead(item.id);

    // Strict role-based destination resolution — guarantees no cross-role breaches!
    final safeRoute = NotificationRouteResolver.resolve(
      currentRole: currentRole,
      notifType: item.type,
      rawActionRoute: item.actionRoute,
      data: item.data,
    );

    NotificationRouteResolver.navigate(context, safeRoute);
  }

  Widget _buildMinimalPatientNotifications({
    required BuildContext context,
    required WidgetRef ref,
    required dynamic session,
    required List<NotificationItemRx> allNotifications,
    required List<NotificationItemRx> unreadNotifs,
    required List<Map<String, dynamic>> followUps,
  }) {
    final l10n = ref.watch(appLocalizationsProvider);
    final hasContent = allNotifications.isNotEmpty || followUps.isNotEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          color: AppColors.textDark,
          tooltip: 'Back',
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                l10n.notifications,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                  letterSpacing: -0.3,
                ),
              ),
            ),
            if (unreadNotifs.isNotEmpty) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${unreadNotifs.length}',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2563EB),
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (unreadNotifs.isNotEmpty)
            TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.done_all_rounded, size: 16, color: Color(0xFF2563EB)),
              label: Text(
                l10n.markReadShort,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF2563EB),
                ),
              ),
              onPressed: () {
                ref.read(notificationsRepositoryProvider).markAllAsRead(
                      role: 'patient',
                      recipientId: session.phone,
                    );
              },
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: !hasContent
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.notifications_none_rounded,
                          size: 32,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No notifications yet',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'You will see updates about appointments, follow-ups, and prescriptions here.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: const Color(0xFF64748B),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              children: [
                // ── Section 1: Upcoming Follow-up Date Banner Cards (if any) ──
                if (followUps.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(left: 2, bottom: 8),
                    child: Text(
                      'UPCOMING FOLLOW-UP',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: const Color(0xFF034DA2),
                      ),
                    ),
                  ),
                  for (final fu in followUps)
                    _PatientFollowUpBannerCard(followUp: fu),
                  const SizedBox(height: 12),
                ],

                // ── Section 2: Recent Activity Timeline ────────────────────────
                if (allNotifications.isNotEmpty) ...[
                  if (followUps.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 2, bottom: 8),
                      child: Text(
                        'RECENT ACTIVITY',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ),
                  for (int i = 0; i < allNotifications.length; i++)
                    Padding(
                      padding: EdgeInsets.only(bottom: i == allNotifications.length - 1 ? 24 : 8),
                      child: _MinimalPatientNotificationCard(
                        item: allNotifications[i],
                        onTap: () => _handleNotificationTap(allNotifications[i], 'patient'),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}

/// Segment Tab Switcher Button
class _SectionTabButton extends StatelessWidget {
  final String title;
  final IconData icon;
  final int badgeCount;
  final Color badgeColor;
  final bool isSelected;
  final VoidCallback onTap;

  const _SectionTabButton({
    required this.title,
    required this.icon,
    required this.badgeCount,
    required this.badgeColor,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? const Color(0xFF034DA2) : const Color(0xFF64748B),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (badgeCount > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$badgeCount',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Card displaying upcoming patient follow-ups recorded from prescriptions.
class _FollowUpCard extends StatelessWidget {
  final Map<String, dynamic> followUp;
  final bool isDoctor;
  final bool isStaff;
  final VoidCallback onCall;
  final VoidCallback onOpenPatient;

  const _FollowUpCard({
    required this.followUp,
    required this.isDoctor,
    required this.isStaff,
    required this.onCall,
    required this.onOpenPatient,
  });

  @override
  Widget build(BuildContext context) {
    final patientName = followUp['patientName'] as String? ?? 'Patient';
    final patientPhone = followUp['patientPhone'] as String? ?? '';
    final doctorName = followUp['doctorName'] as String? ?? 'Doctor';
    final diagnosis = followUp['diagnosis'] as String? ?? '';
    final followUpDateStr = followUp['followUpDate'] as String? ?? '';
    final followUpDate = DateTime.tryParse(followUpDateStr);

    String relativeLabel = 'Upcoming';
    Color badgeColor = const Color(0xFF0284C7);
    Color badgeBg = const Color(0xFFE0F2FE);

    if (followUpDate != null) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final fuDay = DateTime(followUpDate.year, followUpDate.month, followUpDate.day);
      final diff = fuDay.difference(today).inDays;

      if (diff == 0) {
        relativeLabel = 'Today';
        badgeColor = const Color(0xFFDC2626);
        badgeBg = const Color(0xFFFEE2E2);
      } else if (diff == 1) {
        relativeLabel = 'Tomorrow';
        badgeColor = const Color(0xFFD97706);
        badgeBg = const Color(0xFFFEF3C7);
      } else if (diff < 0) {
        relativeLabel = 'Past Due';
        badgeColor = const Color(0xFF64748B);
        badgeBg = const Color(0xFFF1F5F9);
      } else {
        relativeLabel = 'In $diff days';
        badgeColor = const Color(0xFF034DA2);
        badgeBg = const Color(0xFFDBEAFE);
      }
    }

    final formattedDate = followUpDate != null
        ? DateFormat('EEE, d MMM yyyy').format(followUpDate)
        : followUpDateStr;

    final initials = patientName.trim().isNotEmpty
        ? patientName.trim().split(' ').map((e) => e.isNotEmpty ? e[0] : '').take(2).join().toUpperCase()
        : 'PT';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: const Color(0xFFF1F5F9),
                  child: Text(
                    initials,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF334155),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              patientName,
                              style: GoogleFonts.inter(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF0F172A),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              relativeLabel,
                              style: GoogleFonts.inter(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: badgeColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        diagnosis.isNotEmpty
                            ? '$diagnosis · $formattedDate'
                            : '$doctorName · $formattedDate',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: const Color(0xFF64748B),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (isStaff && patientPhone.isNotEmpty) ...[
            const Divider(height: 1, color: Color(0xFFF1F5F9)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onCall,
                      icon: const Icon(Icons.call_rounded, size: 14, color: Color(0xFF034DA2)),
                      label: Text(
                        'Call',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF034DA2),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        minimumSize: const Size(0, 32),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                  if (isDoctor) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: onOpenPatient,
                        icon: const Icon(Icons.badge_rounded, size: 14, color: Colors.white),
                        label: Text(
                          'Chart',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF034DA2),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          minimumSize: const Size(0, 32),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// In-Notification Action Card allowing staff to confirm or reject an appointment.
class _PendingAppointmentActionCard extends StatelessWidget {
  final Appointment appointment;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  const _PendingAppointmentActionCard({
    required this.appointment,
    required this.onAccept,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final dateStr =
        DateFormat('EEE, d MMM · h:mm a').format(appointment.dateTime);
    final initials = appointment.patientName.trim().isNotEmpty
        ? appointment.patientName.trim().split(' ').map((e) => e.isNotEmpty ? e[0] : '').take(2).join().toUpperCase()
        : 'PT';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: const Color(0xFFEFF6FF),
                  child: Text(
                    initials,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1D4ED8),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              appointment.patientName,
                              style: GoogleFonts.inter(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF0F172A),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'Pending',
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${appointment.doctor.name} · ${appointment.patientPhone}',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: const Color(0xFF64748B),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.access_time_rounded, size: 12, color: Color(0xFF034DA2)),
                          const SizedBox(width: 4),
                          Text(
                            dateStr,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF034DA2),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: onReject,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      minimumSize: const Size(0, 34),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text(
                      'Decline',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFDC2626),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: onAccept,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      minimumSize: const Size(0, 34),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text(
                      'Accept',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Minimal information chip describing automated reminders.
class _ReminderScheduleInfoCard extends StatelessWidget {
  final int upcomingCount;
  final List<Appointment> upcomingAppointments;

  const _ReminderScheduleInfoCard({
    required this.upcomingCount,
    required this.upcomingAppointments,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          const Icon(Icons.schedule_rounded, size: 16, color: Color(0xFF034DA2)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Automated reminders active: 24h · 12h · 3h · 30m before visits',
              style: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF475569),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Quick Rejection Reason Picker Bottom Sheet.
class _QuickRejectSheet extends StatefulWidget {
  final Appointment appointment;

  const _QuickRejectSheet({required this.appointment});

  @override
  State<_QuickRejectSheet> createState() => _QuickRejectSheetState();
}

class _QuickRejectSheetState extends State<_QuickRejectSheet> {
  String _selectedPreset = 'Doctor unavailable at requested time';
  final _customCtrl = TextEditingController();

  final _presets = [
    'Doctor unavailable at requested time',
    'Clinic slot fully booked',
    'Emergency / OT schedule conflict',
    'Clinic holiday',
    'Other reason',
  ];

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        top: 20,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Reject Appointment (${widget.appointment.bookingRef})',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Select a reason to inform ${widget.appointment.patientName} via notification and update clinic records.',
            style: GoogleFonts.inter(
              fontSize: 12.5,
              color: const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 14),

          ..._presets.map(
            (p) {
              final isSel = _selectedPreset == p;
              return InkWell(
                onTap: () => setState(() => _selectedPreset = p),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Icon(
                        isSel
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        color: isSel
                            ? const Color(0xFFDC2626)
                            : const Color(0xFF94A3B8),
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          p,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          if (_selectedPreset == 'Other reason') ...[
            const SizedBox(height: 6),
            TextField(
              controller: _customCtrl,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Enter specific cancellation reason...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ],
          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                final reason = _selectedPreset == 'Other reason'
                    ? _customCtrl.text.trim()
                    : _selectedPreset;
                if (reason.isEmpty) return;
                Navigator.of(context).pop(reason);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                elevation: 0,
              ),
              child: Text(
                'Confirm Rejection',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final NotificationItemRx item;
  final String currentRole;
  final VoidCallback onTap;

  const _NotificationTile({
    required this.item,
    required this.currentRole,
    required this.onTap,
  });

  IconData _getIcon() {
    if (item.type.contains('cancel')) return Icons.event_busy_rounded;
    if (item.type == 'bell_call') return Icons.doorbell_rounded;
    if (item.type.startsWith('booking')) return Icons.event_available_rounded;
    if (item.type.contains('follow_up')) return Icons.calendar_today_rounded;
    if (item.type == 'report_uploaded') return Icons.description_rounded;
    if (item.type == 'rx_issued') return Icons.medication_rounded;
    if (item.type.startsWith('bill')) return Icons.receipt_long_rounded;
    if (item.type == 'walk_in_added') return Icons.person_add_rounded;
    if (item.type == 'patient_registered_online') return Icons.how_to_reg_rounded;
    return Icons.notifications_active_rounded;
  }

  Color _getIconColor() {
    if (item.type.contains('cancel') || item.type == 'bell_call') {
      return const Color(0xFFDC2626);
    }
    if (item.type.startsWith('booking')) return const Color(0xFFD97706);
    if (item.type.contains('follow_up')) return const Color(0xFF0284C7);
    if (item.type == 'report_uploaded') return const Color(0xFF4F46E5);
    if (item.type == 'rx_issued') return const Color(0xFF16A34A);
    if (item.type.startsWith('bill')) return const Color(0xFF059669);
    if (item.type == 'walk_in_added') return const Color(0xFF0284C7);
    if (item.type == 'patient_registered_online') return const Color(0xFF7C3AED);
    return const Color(0xFF034DA2);
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat('d MMM · h:mm a').format(item.createdAt);
    final iconColor = _getIconColor();

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: item.isRead ? const Color(0xFFF1F5F9) : const Color(0xFFE2E8F0),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(_getIcon(), size: 16, color: iconColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: item.isRead ? FontWeight.w600 : FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          dateStr,
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            color: const Color(0xFF94A3B8),
                          ),
                        ),
                        if (!item.isRead) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: Color(0xFF034DA2),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.message,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: const Color(0xFF64748B),
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PatientFollowUpBannerCard extends StatelessWidget {
  final Map<String, dynamic> followUp;

  const _PatientFollowUpBannerCard({required this.followUp});

  @override
  Widget build(BuildContext context) {
    final doctorName = followUp['doctorName'] as String? ?? 'Doctor';
    final followUpDateStr = followUp['followUpDate'] as String? ?? '';
    final followUpDate = DateTime.tryParse(followUpDateStr);
    final diagnosis = followUp['diagnosis'] as String? ?? '';
    final notes = followUp['notes'] as String? ?? '';

    String countdown = 'Upcoming';
    Color tagColor = const Color(0xFF0284C7);
    Color tagBg = const Color(0xFFE0F2FE);

    if (followUpDate != null) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final fuDay = DateTime(followUpDate.year, followUpDate.month, followUpDate.day);
      final diff = fuDay.difference(today).inDays;

      if (diff == 0) {
        countdown = 'Today';
        tagColor = const Color(0xFFDC2626);
        tagBg = const Color(0xFFFEE2E2);
      } else if (diff == 1) {
        countdown = 'Tomorrow';
        tagColor = const Color(0xFFD97706);
        tagBg = const Color(0xFFFEF3C7);
      } else if (diff > 1) {
        countdown = 'In $diff days';
        tagColor = const Color(0xFF034DA2);
        tagBg = const Color(0xFFDBEAFE);
      } else {
        countdown = 'Due';
        tagColor = const Color(0xFF64748B);
        tagBg = const Color(0xFFF1F5F9);
      }
    }

    final formattedDate = followUpDate != null
        ? DateFormat('EEEE, d MMMM yyyy').format(followUpDate)
        : followUpDateStr;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBAE6FD), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0284C7).withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.event_available_rounded,
                  color: Color(0xFF034DA2),
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doctorName.startsWith('Dr.') ? doctorName : 'Dr. $doctorName',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      'Follow-Up Consultation',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        color: const Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                decoration: BoxDecoration(
                  color: tagBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  countdown,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: tagColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_month_rounded, size: 15, color: Color(0xFF034DA2)),
                const SizedBox(width: 6),
                Text(
                  formattedDate,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF334155),
                  ),
                ),
              ],
            ),
          ),
          if (diagnosis.isNotEmpty || notes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              diagnosis.isNotEmpty ? diagnosis : notes,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 11.5,
                color: const Color(0xFF64748B),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MinimalPatientNotificationCard extends StatelessWidget {
  final NotificationItemRx item;
  final VoidCallback onTap;

  const _MinimalPatientNotificationCard({
    required this.item,
    required this.onTap,
  });

  String _formatTimeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('d MMM').format(dt);
  }

  IconData _getIcon() {
    if (item.type.contains('cancel')) return Icons.event_busy_rounded;
    if (item.type.startsWith('booking')) return Icons.calendar_today_rounded;
    if (item.type.contains('follow_up')) return Icons.event_available_rounded;
    if (item.type == 'report_uploaded') return Icons.description_rounded;
    if (item.type == 'rx_issued') return Icons.medication_rounded;
    if (item.type.startsWith('bill')) return Icons.receipt_long_rounded;
    return Icons.notifications_none_rounded;
  }

  Color _getIconColor() {
    if (item.type.contains('cancel')) return const Color(0xFFDC2626);
    if (item.type.startsWith('booking')) return const Color(0xFF2563EB);
    if (item.type.contains('follow_up')) return const Color(0xFF16A34A);
    if (item.type == 'report_uploaded') return const Color(0xFF8B5CF6);
    if (item.type == 'rx_issued') return const Color(0xFF10B981);
    if (item.type.startsWith('bill')) return const Color(0xFFD97706);
    return const Color(0xFF64748B);
  }

  Color _getIconBgColor() {
    if (item.type.contains('cancel')) return const Color(0xFFFEF2F2);
    if (item.type.startsWith('booking')) return const Color(0xFFEFF6FF);
    if (item.type.contains('follow_up')) return const Color(0xFFF0FDF4);
    if (item.type == 'report_uploaded') return const Color(0xFFF5F3FF);
    if (item.type == 'rx_issued') return const Color(0xFFECFDF5);
    if (item.type.startsWith('bill')) return const Color(0xFFFFFBEB);
    return const Color(0xFFF8FAFC);
  }

  @override
  Widget build(BuildContext context) {
    final timeStr = _formatTimeAgo(item.createdAt);
    final iconColor = _getIconColor();
    final iconBg = _getIconBgColor();

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: item.isRead
                  ? const Color(0xFFF1F5F9)
                  : const Color(0xFFE2E8F0),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Soft Pastel Icon
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(_getIcon(), size: 18, color: iconColor),
              ),
              const SizedBox(width: 12),

              // Content: Title + Micro-copy
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              fontWeight: item.isRead
                                  ? FontWeight.w600
                                  : FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          timeStr,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF94A3B8),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.message,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: const Color(0xFF64748B),
                        height: 1.35,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              // Unread blue dot & Chevron
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!item.isRead) ...[
                    const SizedBox(width: 8),
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Color(0xFF2563EB),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: Color(0xFFCBD5E1),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
