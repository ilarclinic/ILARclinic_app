import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/notification_item_rx.dart';
import 'notification_service.dart';
import 'sound_service.dart';

class NotificationBannerService {
  static void showFloatingBanner(
    BuildContext context, {
    required NotificationItemRx notification,
    VoidCallback? onTap,
  }) {
    if (NotificationService().isMuted) return;

    // Trigger audible tone on device
    try {
      SystemSound.play(SystemSoundType.alert);
      if (notification.type == 'bell_call') {
        SoundService.playDoorbellChime();
      } else {
        SoundService.playNotificationSound();
      }
    } catch (_) {}

    final isCritical =
        notification.priority == NotificationPriority.critical;
    final isHigh = notification.priority == NotificationPriority.high;

    Color bg = const Color(0xFF0F172A);
    Color border = const Color(0xFF334155);
    IconData icon = Icons.notifications_active_rounded;
    Color iconColor = const Color(0xFF38BDF8);

    if (notification.type == 'bell_call') {
      bg = const Color(0xFF7F1D1D);
      border = const Color(0xFFEF4444);
      icon = Icons.doorbell_rounded;
      iconColor = const Color(0xFFFCA5A5);
    } else if (notification.type == 'booking_cancelled_by_patient') {
      bg = const Color(0xFF450A0A);
      border = const Color(0xFFDC2626);
      icon = Icons.event_busy_rounded;
      iconColor = const Color(0xFFF87171);
    } else if (notification.type == 'booking_cancelled') {
      bg = const Color(0xFF450A0A);
      border = const Color(0xFFEF4444);
      icon = Icons.cancel_outlined;
      iconColor = const Color(0xFFFCA5A5);
    } else if (notification.type == 'booking_request') {
      bg = const Color(0xFF78350F);
      border = const Color(0xFFF59E0B);
      icon = Icons.event_available_rounded;
      iconColor = const Color(0xFFFCD34D);
    } else if (notification.type == 'booking_confirmed') {
      bg = const Color(0xFF064E3B);
      border = const Color(0xFF10B981);
      icon = Icons.task_alt_rounded;
      iconColor = const Color(0xFF6EE7B7);
    } else if (notification.type == 'booking_rescheduled') {
      bg = const Color(0xFF78350F);
      border = const Color(0xFFF59E0B);
      icon = Icons.edit_calendar_rounded;
      iconColor = const Color(0xFFFCD34D);
    } else if (notification.type == 'walk_in_added') {
      bg = const Color(0xFF0C4A6E);
      border = const Color(0xFF0284C7);
      icon = Icons.person_add_alt_1_rounded;
      iconColor = const Color(0xFF38BDF8);
    } else if (notification.type == 'patient_registered_online') {
      bg = const Color(0xFF082F49);
      border = const Color(0xFF0284C7);
      icon = Icons.how_to_reg_rounded;
      iconColor = const Color(0xFF38BDF8);
    } else if (notification.type == 'bill_review_request') {
      bg = const Color(0xFF2E1065);
      border = const Color(0xFF9333EA);
      icon = Icons.rate_review_rounded;
      iconColor = const Color(0xFFD8B4FE);
    } else if (notification.type == 'bill_created') {
      bg = const Color(0xFF0F172A);
      border = const Color(0xFF3B82F6);
      icon = Icons.receipt_long_rounded;
      iconColor = const Color(0xFF60A5FA);
    } else if (notification.type == 'bill_approved') {
      bg = const Color(0xFF064E3B);
      border = const Color(0xFF10B981);
      icon = Icons.check_circle_outline_rounded;
      iconColor = const Color(0xFF6EE7B7);
    } else if (notification.type == 'bill_rejected') {
      bg = const Color(0xFF450A0A);
      border = const Color(0xFFEF4444);
      icon = Icons.highlight_off_rounded;
      iconColor = const Color(0xFFFCA5A5);
    } else if (notification.type == 'bill_paid' || notification.type == 'bill_marked_paid') {
      bg = const Color(0xFF064E3B);
      border = const Color(0xFF10B981);
      icon = Icons.payments_rounded;
      iconColor = const Color(0xFF6EE7B7);
    } else if (notification.type == 'rx_issued') {
      bg = const Color(0xFF064E3B);
      border = const Color(0xFF10B981);
      icon = Icons.medication_rounded;
      iconColor = const Color(0xFF6EE7B7);
    } else if (notification.type == 'report_uploaded') {
      bg = const Color(0xFF1E1B4B);
      border = const Color(0xFF6366F1);
      icon = Icons.description_rounded;
      iconColor = const Color(0xFFA5B4FC);
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.only(left: 16, right: 16, bottom: 20),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        backgroundColor: bg,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border, width: 1.2),
        ),
        duration: Duration(seconds: isCritical ? 6 : (isHigh ? 4 : 3)),
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: border.withValues(alpha: 0.3),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notification.title,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    notification.message,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFFCBD5E1),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 8),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: iconColor,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  backgroundColor: border.withValues(alpha: 0.25),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: () {
                  messenger.hideCurrentSnackBar();
                  onTap();
                },
                child: const Text('View', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
