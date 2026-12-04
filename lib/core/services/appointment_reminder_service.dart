import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../models/appointment_model.dart';
import '../models/notification_item_rx.dart';
import 'notification_service.dart';

/// Service responsible for scheduling and cancelling 4-stage appointment reminders:
/// 1. 24 hours before (1 day prior)
/// 2. 12 hours before
/// 3. 3 hours before
/// 4. 30 minutes before
class AppointmentReminderService {
  static int _baseId(String appointmentId) {
    return (appointmentId.hashCode & 0x7FFFFFFF) % 1000000 * 10;
  }

  /// Schedules all valid future reminder notifications for [appointment].
  /// Skips triggers if [remindersEnabled] is false or if the trigger time has passed.
  static Future<void> scheduleAllReminders({
    required Appointment appointment,
    required bool remindersEnabled,
  }) async {
    final base = _baseId(appointment.id);

    // Cancel any previous schedules for this appointment first
    await cancelAllReminders(appointment.id);

    if (!remindersEnabled) {
      debugPrint('Reminders disabled by patient preference. Skipping appointment ${appointment.bookingRef}');
      return;
    }

    // Only schedule for active appointments
    if (appointment.status != AppointmentStatus.confirmed &&
        appointment.status != AppointmentStatus.pending) {
      return;
    }

    final aptTime = appointment.dateTime;
    final now = DateTime.now();
    final timeStr = DateFormat('h:mm a').format(aptTime);
    final docName = 'Dr. ${appointment.doctor.name}';
    final location = appointment.locationName;

    // Stage 1: 24 Hours Before (1 Day)
    final t24 = aptTime.subtract(const Duration(hours: 24));
    if (t24.isAfter(now)) {
      await NotificationService().scheduleLocalNotification(
        id: base + 1,
        title: 'Appointment Tomorrow ⏰',
        body: 'Reminder: You have an appointment tomorrow at $timeStr with $docName at ILAR Clinic ($location).',
        scheduledDate: t24,
        priority: NotificationPriority.normal,
        payload: '/appointments/${appointment.id}',
      );
    }

    // Stage 2: 12 Hours Before
    final t12 = aptTime.subtract(const Duration(hours: 12));
    if (t12.isAfter(now)) {
      await NotificationService().scheduleLocalNotification(
        id: base + 2,
        title: 'Upcoming Visit in 12 Hours 🗓️',
        body: 'Your consultation with $docName is in 12 hours at $timeStr. Clinic: $location.',
        scheduledDate: t12,
        priority: NotificationPriority.normal,
        payload: '/appointments/${appointment.id}',
      );
    }

    // Stage 3: 3 Hours Before
    final t3 = aptTime.subtract(const Duration(hours: 3));
    if (t3.isAfter(now)) {
      await NotificationService().scheduleLocalNotification(
        id: base + 3,
        title: 'Appointment in 3 Hours ⏳',
        body: 'Please plan your commute. $docName will see you at $timeStr. Please bring previous prescriptions & diagnostic reports.',
        scheduledDate: t3,
        priority: NotificationPriority.high,
        payload: '/appointments/${appointment.id}',
      );
    }

    // Stage 4: 30 Minutes Before
    final t30 = aptTime.subtract(const Duration(minutes: 30));
    if (t30.isAfter(now)) {
      await NotificationService().scheduleLocalNotification(
        id: base + 4,
        title: 'Starting in 30 Mins — Please Check In 🏥',
        body: 'Your visit starts shortly ($timeStr). Please present Booking Ref ${appointment.bookingRef} at reception desk on arrival.',
        scheduledDate: t30,
        priority: NotificationPriority.high,
        payload: '/appointments/${appointment.id}',
      );
    }

    debugPrint('Scheduled reminder sequence (24h, 12h, 3h, 30m) for ${appointment.bookingRef}');
  }

  /// Cancels all 4 scheduled reminder notifications for an appointment.
  static Future<void> cancelAllReminders(String appointmentId) async {
    final base = _baseId(appointmentId);
    for (int offset = 1; offset <= 4; offset++) {
      await NotificationService().cancelLocalNotification(base + offset);
    }
  }
}
