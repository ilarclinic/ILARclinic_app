import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/models/notification_item_rx.dart';
import '../../../core/providers/live_notifications_provider.dart';
import '../../../core/routing/notification_route_resolver.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/sound_service.dart';
import '../../../doctor/data/models/bell_call_rx.dart';
import '../../../doctor/providers/doctor_providers.dart';

/// Ultra-minimal, scannable, high-density Notification & Front-Desk Alert Tab
/// for the Receptionist module. Seamlessly embeds directly inside [ReceptionistShell]
/// as a first-class navigation tab.
class ReceptionistNotificationsScreen extends ConsumerStatefulWidget {
  const ReceptionistNotificationsScreen({super.key});

  @override
  ConsumerState<ReceptionistNotificationsScreen> createState() =>
      _ReceptionistNotificationsScreenState();
}

class _ReceptionistNotificationsScreenState
    extends ConsumerState<ReceptionistNotificationsScreen> {
  String _selectedFilter = 'All';

  @override
  Widget build(BuildContext context) {
    final allNotifs =
        ref.watch(liveNotificationsStreamProvider).valueOrNull ?? [];
    final activeBell = ref.watch(activeBellCallStreamProvider).valueOrNull;
    final isMuted = NotificationService().isMuted;

    // Filter notifications relevant to Receptionist
    final receptionNotifs = allNotifs.where((n) {
      if (n.recipientRole == 'patient' || n.recipientRole == 'doctor') {
        return false;
      }
      return true;
    }).toList();

    final unreadNotifs = receptionNotifs.where((n) => !n.isRead).toList();

    // Category filter
    final filteredNotifs = receptionNotifs.where((n) {
      if (_selectedFilter == 'Unread') return !n.isRead;
      if (_selectedFilter == 'Bookings') {
        return n.type.startsWith('booking') || n.type.contains('appointment');
      }
      if (_selectedFilter == 'Doctor Chimes') return n.type == 'bell_call';
      if (_selectedFilter == 'Bills') return n.type.startsWith('bill');
      return true;
    }).toList();

    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Active Doctor Call Banner (If Ringing) ──────────────────────
            if (activeBell != null && activeBell.isRinging)
              _buildActiveBellBanner(activeBell),

            // ── Minimal Top Header ──────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              child: Row(
                children: [
                  if (canPop) ...[
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                      color: const Color(0xFF0F172A),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(
                      'Reception Alerts',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  if (unreadNotifs.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Text(
                        '${unreadNotifs.length} new',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF034DA2),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  // Mute / Unmute
                  IconButton(
                    icon: Icon(
                      isMuted
                          ? Icons.notifications_off_rounded
                          : Icons.notifications_outlined,
                      color: isMuted
                          ? const Color(0xFFDC2626)
                          : const Color(0xFF64748B),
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
                                ? 'Alert sounds muted.'
                                : 'Alert sounds unmuted.',
                          ),
                          duration: const Duration(seconds: 1),
                        ),
                      );
                    },
                  ),
                  if (unreadNotifs.isNotEmpty)
                    TextButton.icon(
                      icon: const Icon(Icons.done_all_rounded, size: 16),
                      label: Text(
                        'Mark all read',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF034DA2),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                      ),
                      onPressed: () {
                        ref
                            .read(notificationsRepositoryProvider)
                            .markAllAsRead(
                              role: 'receptionist',
                              recipientId: 'receptionist',
                            );
                      },
                    ),
                ],
              ),
            ),

            // ── Compact Filter Pills ─────────────────────────────────────────
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              child: Row(
                children: [
                  _filterPill('All', receptionNotifs.length),
                  const SizedBox(width: 8),
                  _filterPill('Unread', unreadNotifs.length),
                  const SizedBox(width: 8),
                  _filterPill('Bookings'),
                  const SizedBox(width: 8),
                  _filterPill('Doctor Chimes'),
                  const SizedBox(width: 8),
                  _filterPill('Bills'),
                ],
              ),
            ),

            const SizedBox(height: 8),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),

            // ── Minimalist Notification Feed ─────────────────────────────────
            Expanded(
              child: filteredNotifs.isEmpty
                  ? _buildEmptyState()
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 14),
                      itemCount: filteredNotifs.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final notif = filteredNotifs[index];
                        return _buildMinimalCard(notif);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveBellBanner(BellCallRx bell) {
    return Container(
      width: double.infinity,
      color: const Color(0xFFDC2626),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.notifications_active_rounded,
              color: Colors.white, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${bell.doctorName} Calling Reception!',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    fontSize: 14,
                  ),
                ),
                Text(
                  'Doctor is requesting front-desk assistance',
                  style: GoogleFonts.inter(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFFDC2626),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () async {
              SoundService.stopDoorbellChime();
              await ref.read(bellCallsRepositoryProvider).acknowledgeCall(bell.id);
            },
            child: Text(
              'Acknowledge',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterPill(String label, [int? count]) {
    final isSelected = _selectedFilter == label;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => setState(() => _selectedFilter = label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF034DA2) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF034DA2)
                : const Color(0xFFCBD5E1),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? Colors.white : const Color(0xFF475569),
              ),
            ),
            if (count != null && count > 0) ...[
              const SizedBox(width: 5),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.25)
                      : const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$count',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? Colors.white : const Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMinimalCard(NotificationItemRx notif) {
    final isUnread = !notif.isRead;
    final timeStr = _formatRelativeTime(notif.createdAt);

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _handleCardTap(notif),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isUnread ? const Color(0xFFF0F7FF) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isUnread
                ? const Color(0xFFBFDBFE)
                : const Color(0xFFE2E8F0),
            width: isUnread ? 1.2 : 1.0,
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
            // Category Icon Badge
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _getIconBgColor(notif),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                _getIconData(notif),
                size: 18,
                color: _getIconFgColor(notif),
              ),
            ),
            const SizedBox(width: 12),

            // Content Column
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          notif.title,
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            fontWeight: isUnread ? FontWeight.w700 : FontWeight.w600,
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
                          color: const Color(0xFF94A3B8),
                        ),
                      ),
                      if (isUnread) ...[
                        const SizedBox(width: 6),
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: Color(0xFF034DA2),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    notif.message,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: const Color(0xFF475569),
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
    );
  }

  void _handleCardTap(NotificationItemRx notif) {
    if (!notif.isRead) {
      ref.read(notificationsRepositoryProvider).markAsRead(notif.id);
    }
    final target = NotificationRouteResolver.resolve(
      currentRole: 'receptionist',
      notifType: notif.type,
      rawActionRoute: notif.actionRoute,
      data: notif.data,
    );
    NotificationRouteResolver.navigate(context, target);
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              size: 36,
              color: Color(0xFF94A3B8),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'All caught up',
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF334155),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'No reception alerts to show at this time',
            style: GoogleFonts.inter(
              fontSize: 12.5,
              color: const Color(0xFF94A3B8),
            ),
          ),
        ],
      ),
    );
  }

  IconData _getIconData(NotificationItemRx notif) {
    if (notif.type.contains('cancelled')) return Icons.cancel_outlined;
    if (notif.type == 'bell_call') return Icons.notifications_active_rounded;
    if (notif.type.startsWith('booking') || notif.type.contains('appointment')) {
      return Icons.calendar_month_rounded;
    }
    if (notif.type == 'report_uploaded') return Icons.description_outlined;
    if (notif.type.startsWith('bill')) return Icons.receipt_long_rounded;
    return Icons.notifications_outlined;
  }

  Color _getIconBgColor(NotificationItemRx notif) {
    if (notif.type.contains('cancelled')) return const Color(0xFFFEE2E2);
    if (notif.type == 'bell_call') return const Color(0xFFFEE2E2);
    if (notif.type.startsWith('booking') || notif.type.contains('appointment')) {
      return const Color(0xFFDCFCE7);
    }
    if (notif.type == 'report_uploaded') return const Color(0xFFDBEAFE);
    if (notif.type.startsWith('bill')) return const Color(0xFFFEF3C7);
    return const Color(0xFFF1F5F9);
  }

  Color _getIconFgColor(NotificationItemRx notif) {
    if (notif.type.contains('cancelled')) return const Color(0xFFDC2626);
    if (notif.type == 'bell_call') return const Color(0xFFDC2626);
    if (notif.type.startsWith('booking') || notif.type.contains('appointment')) {
      return const Color(0xFF16A34A);
    }
    if (notif.type == 'report_uploaded') return const Color(0xFF2563EB);
    if (notif.type.startsWith('bill')) return const Color(0xFFD97706);
    return const Color(0xFF475569);
  }

  String _formatRelativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    return '${dt.day}/${dt.month}';
  }
}
