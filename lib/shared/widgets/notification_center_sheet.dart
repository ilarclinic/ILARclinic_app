import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/models/notification_item_rx.dart';
import '../../core/providers/live_notifications_provider.dart';
import '../../core/providers/session_provider.dart';
import '../../core/routing/notification_route_resolver.dart';
import '../../core/services/notification_service.dart';

class NotificationCenterSheet extends ConsumerStatefulWidget {
  const NotificationCenterSheet({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const NotificationCenterSheet(),
    );
  }

  @override
  ConsumerState<NotificationCenterSheet> createState() =>
      _NotificationCenterSheetState();
}

class _NotificationCenterSheetState
    extends ConsumerState<NotificationCenterSheet> {
  String _selectedFilter = 'All';

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final notifs = ref.watch(liveNotificationsStreamProvider).value ?? [];
    final isMuted = NotificationService().isMuted;

    final filtered = notifs.where((n) {
      if (_selectedFilter == 'Unread') return !n.isRead;
      if (_selectedFilter == 'Appointments') {
        return n.type.startsWith('booking');
      }
      if (_selectedFilter == 'Reports') return n.type == 'report_uploaded';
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

    String currentRole = 'all';
    String currentId = '';
    if (session.isPatient) {
      currentRole = 'patient';
      currentId = session.phone;
    } else if (session.isDoctor) {
      currentRole = 'doctor';
      currentId = session.uid;
    } else if (session.isReceptionist) {
      currentRole = 'receptionist';
      currentId = 'receptionist';
    }

    return Padding(
      padding: EdgeInsets.only(
        top: 20,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.notifications_active_rounded,
                      color: Color(0xFF034DA2), size: 22),
                  const SizedBox(width: 8),
                  Text(
                    'Notifications',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  // Mute / Unmute Toggle for Staff
                  if (session.isDoctor || session.isReceptionist) ...[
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
                  ],
                  TextButton(
                    onPressed: notifs.isEmpty
                        ? null
                        : () {
                            ref
                                .read(notificationsRepositoryProvider)
                                .markAllAsRead(
                                  role: currentRole,
                                  recipientId: currentId,
                                );
                          },
                    child: const Text('Mark all read'),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Filters
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip('All'),
                const SizedBox(width: 6),
                _buildFilterChip('Unread'),
                const SizedBox(width: 6),
                _buildFilterChip('Appointments'),
                const SizedBox(width: 6),
                _buildFilterChip('Reports'),
                const SizedBox(width: 6),
                _buildFilterChip('Rx'),
                const SizedBox(width: 6),
                _buildFilterChip('Bills'),
                const SizedBox(width: 6),
                _buildFilterChip('Staff Alerts'),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Notification List
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.55,
            ),
            child: filtered.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.notifications_none_rounded,
                            size: 40,
                            color: Colors.grey.withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'No notifications',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: filtered.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 8),
                    itemBuilder: (context, idx) {
                      final item = filtered[idx];
                      return _NotificationTile(item: item);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label) {
    final isSel = _selectedFilter == label;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSel ? const Color(0xFF034DA2) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
            color: isSel ? Colors.white : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }
}

class _NotificationTile extends ConsumerWidget {
  final NotificationItemRx item;

  const _NotificationTile({required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateStr = DateFormat('d MMM · h:mm a').format(item.createdAt);

    IconData icon = Icons.notifications_rounded;
    Color iconColor = const Color(0xFF034DA2);
    Color bg = item.isRead ? Colors.white : const Color(0xFFF0F9FF);

    if (item.type == 'bell_call') {
      icon = Icons.doorbell_rounded;
      iconColor = const Color(0xFFDC2626);
      if (!item.isRead) bg = const Color(0xFFFEF2F2);
    } else if (item.type.startsWith('booking')) {
      icon = Icons.event_available_rounded;
      iconColor = const Color(0xFFD97706);
    } else if (item.type == 'report_uploaded') {
      icon = Icons.description_rounded;
      iconColor = const Color(0xFF4F46E5);
    } else if (item.type == 'rx_issued') {
      icon = Icons.medication_rounded;
      iconColor = const Color(0xFF16A34A);
    } else if (item.type.startsWith('bill')) {
      icon = Icons.receipt_long_rounded;
      iconColor = const Color(0xFF059669);
      if (!item.isRead) bg = const Color(0xFFF0FDF4);
    } else if (item.type == 'walk_in_added') {
      icon = Icons.person_add_rounded;
      iconColor = const Color(0xFF0284C7);
    } else if (item.type == 'patient_registered_online') {
      icon = Icons.how_to_reg_rounded;
      iconColor = const Color(0xFF7C3AED);
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: item.isRead ? const Color(0xFFE2E8F0) : const Color(0xFFBAE6FD),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight:
                              item.isRead ? FontWeight.w600 : FontWeight.w700,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    Text(
                      dateStr,
                      style: GoogleFonts.inter(
                        fontSize: 11,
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
                    color: const Color(0xFF475569),
                  ),
                ),
                if (item.actionRoute != null) ...[
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: () {
                      ref
                          .read(notificationsRepositoryProvider)
                          .markAsRead(item.id);
                      Navigator.of(context).pop();
                      final session = ref.read(sessionProvider);
                      final currentRole = session.isReceptionist
                          ? 'receptionist'
                          : (session.isDoctor ? 'doctor' : 'patient');
                      final safeRoute = NotificationRouteResolver.resolve(
                        currentRole: currentRole,
                        notifType: item.type,
                        rawActionRoute: item.actionRoute,
                        data: item.data,
                      );
                      context.push(safeRoute);
                    },
                    child: Text(
                      'Open details →',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF034DA2),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
