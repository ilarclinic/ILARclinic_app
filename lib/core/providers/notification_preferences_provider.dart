import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/patient_notification_preferences.dart';
import '../services/appointment_reminder_service.dart';
import '../services/firestore_collections.dart';
import 'appointments_provider.dart';
import 'session_provider.dart';

class NotificationPreferencesNotifier
    extends StateNotifier<PatientNotificationPreferences> {
  final Ref _ref;
  String _currentPhone = '';

  NotificationPreferencesNotifier(this._ref)
      : super(PatientNotificationPreferences.defaults());

  Future<void> loadForPhone(String rawPhone) async {
    final cleanDigits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanDigits.isEmpty) return;

    final last10 = cleanDigits.length >= 10
        ? cleanDigits.substring(cleanDigits.length - 10)
        : cleanDigits;
    final e164 = '+91$last10';
    _currentPhone = e164;

    try {
      final doc = await FirebaseFirestore.instance
          .collection(FirestoreCollections.users)
          .doc(e164)
          .get();

      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        if (data['notificationPreferences'] is Map) {
          final prefMap = Map<String, dynamic>.from(data['notificationPreferences'] as Map);
          state = PatientNotificationPreferences.fromJson(prefMap);
          debugPrint('Loaded patient notification preferences for $e164');
          return;
        }
      }
    } catch (e) {
      debugPrint('NotificationPreferences load error: $e');
    }
  }

  Future<void> updateAppointmentReminders(bool enabled) async {
    state = state.copyWith(
      appointmentReminders: enabled,
      lastUpdated: DateTime.now(),
    );
    await _persist();

    // Trigger reminder synchronization
    final apts = _ref.read(appointmentsProvider);
    if (!enabled) {
      for (final apt in apts) {
        await AppointmentReminderService.cancelAllReminders(apt.id);
      }
      debugPrint('Cancelled all appointment reminders due to preference toggle OFF');
    } else {
      for (final apt in apts) {
        await AppointmentReminderService.scheduleAllReminders(
          appointment: apt,
          remindersEnabled: true,
        );
      }
      debugPrint('Rescheduled appointment reminders due to preference toggle ON');
    }
  }

  Future<void> updatePrescriptionAlerts(bool enabled) async {
    state = state.copyWith(
      prescriptionAlerts: enabled,
      lastUpdated: DateTime.now(),
    );
    await _persist();
  }

  Future<void> updateClinicAnnouncements(bool enabled) async {
    state = state.copyWith(
      clinicAnnouncements: enabled,
      lastUpdated: DateTime.now(),
    );
    await _persist();
  }

  Future<void> _persist() async {
    if (_currentPhone.isEmpty) {
      final session = _ref.read(sessionProvider);
      final cleanDigits = session.phone.replaceAll(RegExp(r'[^0-9]'), '');
      if (cleanDigits.length >= 10) {
        _currentPhone = '+91${cleanDigits.substring(cleanDigits.length - 10)}';
      }
    }
    if (_currentPhone.isEmpty) return;

    try {
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.users)
          .doc(_currentPhone)
          .set({
        'notificationPreferences': state.toJson(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      debugPrint('Persisted notification preferences to Firestore for $_currentPhone');
    } catch (e) {
      debugPrint('Failed to persist notification preferences: $e');
    }
  }
}

final notificationPreferencesProvider = StateNotifierProvider<
    NotificationPreferencesNotifier, PatientNotificationPreferences>((ref) {
  final notifier = NotificationPreferencesNotifier(ref);
  final session = ref.watch(sessionProvider);
  if (session.phone.isNotEmpty) {
    notifier.loadForPhone(session.phone);
  }
  return notifier;
});
