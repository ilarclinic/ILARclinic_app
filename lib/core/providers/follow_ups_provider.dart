import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/follow_up_reminder_service.dart';

/// Provides a real-time list of all patient follow-up reminders recorded from prescriptions.
final followUpsStreamProvider =
    StreamProvider<List<Map<String, dynamic>>>((ref) {
  return FollowUpReminderService.streamUpcomingFollowUps();
});
