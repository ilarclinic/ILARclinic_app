import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../models/appointment_model.dart';
import '../models/notification_item_rx.dart';
import 'notification_service.dart';

class ReminderScheduleSpec {
  final int id;
  final Duration leadTime;
  final DateTime triggerAt;
  final String title;
  final String body;
  final NotificationPriority priority;

  const ReminderScheduleSpec({
    required this.id,
    required this.leadTime,
    required this.triggerAt,
    required this.title,
    required this.body,
    required this.priority,
  });
}

/// Service responsible for scheduling and cancelling 5-stage reminders for
/// accepted (confirmed) appointments:
/// 1. 24 hours before (1 day prior)
/// 2. 12 hours before
/// 3. 6 hours before
/// 4. 1 hour before
/// 5. 30 minutes before
class AppointmentReminderService {
  static const int stageCount = 5;

  static int _baseId(String appointmentId) {
    return (appointmentId.hashCode & 0x7FFFFFFF) % 1000000 * 10;
  }

  /// Pure builder for all valid future reminder specs for an accepted appointment.
  static List<ReminderScheduleSpec> buildReminderSpecs({
    required Appointment appointment,
    required bool remindersEnabled,
    DateTime? now,
  }) {
    if (!remindersEnabled) return const [];
    // Only schedule reminders for accepted (confirmed) appointments.
    if (appointment.status != AppointmentStatus.confirmed) {
      return const [];
    }

    final currentTime = now ?? DateTime.now();
    final base = _baseId(appointment.id);
    final aptTime = appointment.dateTime;
    final timeStr = DateFormat('h:mm a').format(aptTime);
    final docName = 'Dr. ${appointment.doctor.name}';
    final location = appointment.locationName;

    final stages = <(Duration, String, String, NotificationPriority)>[
      (
        const Duration(hours: 24),
        'Appointment Tomorrow ⏰',
        'Reminder: You have an appointment tomorrow at $timeStr with $docName at ILAR Clinic ($location).',
        NotificationPriority.normal,
      ),
      (
        const Duration(hours: 12),
        'Upcoming Visit in 12 Hours 🗓️',
        'Your consultation with $docName is in 12 hours at $timeStr. Clinic: $location.',
        NotificationPriority.normal,
      ),
      (
        const Duration(hours: 6),
        'Appointment in 6 Hours ⏳',
        'Reminder: Your accepted visit with $docName is in 6 hours ($timeStr) at $location.',
        NotificationPriority.normal,
      ),
      (
        const Duration(hours: 1),
        'Appointment in 1 Hour 🕒',
        'Please get ready for your visit with $docName at $timeStr ($location). Bring previous prescriptions & reports if any.',
        NotificationPriority.high,
      ),
      (
        const Duration(minutes: 30),
        'Starting in 30 Mins — Please Check In 🏥',
        'Your visit starts shortly ($timeStr). Please present Booking Ref ${appointment.bookingRef} at reception desk on arrival.',
        NotificationPriority.high,
      ),
    ];

    final specs = <ReminderScheduleSpec>[];
    for (var i = 0; i < stages.length; i++) {
      final (lead, title, body, priority) = stages[i];
      final triggerAt = aptTime.subtract(lead);
      if (triggerAt.isAfter(currentTime)) {
        specs.add(
          ReminderScheduleSpec(
            id: base + i + 1,
            leadTime: lead,
            triggerAt: triggerAt,
            title: title,
            body: body,
            priority: priority,
          ),
        );
      }
    }
    return specs;
  }

  /// Schedules all valid future reminder notifications for [appointment].
  /// Skips triggers if [remindersEnabled] is false, status is not confirmed,
  /// or if the trigger time has already passed.
  static Future<void> scheduleAllReminders({
    required Appointment appointment,
    required bool remindersEnabled,
  }) async {
    // Cancel any previous schedules for this appointment first.
    await cancelAllReminders(appointment.id);

    if (!remindersEnabled) {
      debugPrint(
          'Reminders disabled by patient preference. Skipping appointment ${appointment.bookingRef}');
      return;
    }

    if (appointment.status != AppointmentStatus.confirmed) {
      return;
    }

    final specs = buildReminderSpecs(
      appointment: appointment,
      remindersEnabled: remindersEnabled,
    );

    for (final spec in specs) {
      await NotificationService().scheduleLocalNotification(
        id: spec.id,
        title: spec.title,
        body: spec.body,
        scheduledDate: spec.triggerAt,
        priority: spec.priority,
        payload: '/appointments/${appointment.id}',
      );
    }

    debugPrint(
        'Scheduled ${specs.length} reminder(s) (24h, 12h, 6h, 1h, 30m) for ${appointment.bookingRef}');
  }

  /// Cancels all 5 scheduled reminder notifications for an appointment.
  static Future<void> cancelAllReminders(String appointmentId) async {
    final base = _baseId(appointmentId);
    for (int offset = 1; offset <= stageCount; offset++) {
      await NotificationService().cancelLocalNotification(base + offset);
    }
  }
}
