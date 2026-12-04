import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../models/notification_item_rx.dart';
import 'brevo_email_service.dart';
import 'clinic_notification_service.dart';

/// Service managing doctor Rx follow-up dates and sending multi-role notifications
/// (Email, Doctor in-app, Patient in-app, Receptionist in-app) 1 day before the follow-up date.
class FollowUpReminderService {
  static const String collection = 'follow_up_reminders';

  /// Registers a patient follow-up reminder from a finalized prescription.
  static Future<void> registerFollowUp({
    required String prescriptionId,
    required String patientName,
    required String patientPhone,
    required String doctorId,
    required String doctorName,
    required DateTime followUpDate,
    String? diagnosis,
    String? notes,
  }) async {
    // 1 Day before the follow-up date (at 8:00 AM)
    final reminderDate = followUpDate.subtract(const Duration(days: 1));
    final id = 'fu_$prescriptionId';

    try {
      await FirebaseFirestore.instance.collection(collection).doc(id).set({
        'id': id,
        'prescriptionId': prescriptionId,
        'patientName': patientName,
        'patientPhone': patientPhone,
        'doctorId': doctorId,
        'doctorName': doctorName,
        'followUpDate': followUpDate.toIso8601String(),
        'reminderDate': reminderDate.toIso8601String(),
        'isEmailSent': false,
        'isNotified': false,
        'diagnosis': diagnosis ?? '',
        'notes': notes ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      debugPrint('Registered follow-up reminder for $patientName on $followUpDate (Alert: $reminderDate)');

      // If the reminder date has arrived, dispatch notifications immediately
      if (DateTime.now().isAfter(reminderDate)) {
        await checkAndSendPendingReminders();
      }
    } catch (e) {
      debugPrint('registerFollowUp notice: $e');
    }
  }

  /// Scans Firestore for pending follow-ups where reminderDate has arrived.
  /// Dispatches:
  /// 1. Brevo Email to ilarclinic@gmail.com
  /// 2. Doctor In-App Notification
  /// 3. Patient In-App Notification
  /// 4. Receptionist In-App Notification
  static Future<void> checkAndSendPendingReminders() async {
    try {
      final now = DateTime.now();
      final query = await FirebaseFirestore.instance
          .collection(collection)
          .where('isNotified', isEqualTo: false)
          .get();

      for (final doc in query.docs) {
        final data = doc.data();
        final remDateStr = data['reminderDate'] as String?;
        if (remDateStr == null) continue;

        final remDate = DateTime.tryParse(remDateStr);
        if (remDate != null && now.isAfter(remDate)) {
          final patientName = data['patientName'] as String? ?? 'Patient';
          final patientPhone = data['patientPhone'] as String? ?? '';
          final doctorName = data['doctorName'] as String? ?? 'Doctor';
          final doctorId = data['doctorId'] as String? ?? 'ramprasath';
          final diagnosis = data['diagnosis'] as String? ?? '';
          final notes = data['notes'] as String? ?? '';
          final followUpDate =
              DateTime.tryParse(data['followUpDate'] as String? ?? '') ?? now;
          final dateStr = DateFormat('EEE, d MMM').format(followUpDate);
          final ts = DateTime.now().millisecondsSinceEpoch.toString();

          // 1. Brevo Email to ilarclinic@gmail.com
          await BrevoEmailService.sendFollowUpReminderEmail(
            patientName: patientName,
            patientPhone: patientPhone,
            doctorName: doctorName,
            followUpDate: followUpDate,
            diagnosis: diagnosis,
            notes: notes,
          );

          // 2. In-App Notification to Doctor
          await ClinicNotificationService.dispatch(
            id: 'notif_fu_doc_${doc.id}_$ts',
            type: 'follow_up_reminder_doctor',
            recipientRole: 'doctor',
            recipientId: doctorId,
            title: 'Patient Follow-Up Tomorrow 🩺',
            message: '$patientName has a scheduled clinical follow-up tomorrow ($dateStr)${diagnosis.isNotEmpty ? ' for $diagnosis' : ''}.',
            priority: NotificationPriority.high,
            actionRoute: '/doctor/patients/$patientPhone',
            data: {'patientPhone': patientPhone, 'followUpDate': followUpDate.toIso8601String()},
            showLocalBanner: false,
          );

          // 3. In-App Notification to Patient
          if (patientPhone.isNotEmpty) {
            await ClinicNotificationService.dispatch(
              id: 'notif_fu_pt_${doc.id}_$ts',
              type: 'follow_up_reminder_patient',
              recipientRole: 'patient',
              recipientId: patientPhone,
              title: 'Upcoming Follow-Up Tomorrow 🗓️',
              message: 'Reminder: Dr. $doctorName advised a follow-up consultation tomorrow ($dateStr). Please check in on arrival or call clinic.',
              priority: NotificationPriority.high,
              actionRoute: '/records',
              data: {'followUpDate': followUpDate.toIso8601String()},
              showLocalBanner: false,
            );
          }

          // 4. In-App Notification to Receptionist
          await ClinicNotificationService.dispatch(
            id: 'notif_fu_rec_${doc.id}_$ts',
            type: 'follow_up_reminder_receptionist',
            recipientRole: 'receptionist',
            recipientId: 'receptionist',
            title: 'Patient Follow-Up Scheduled Tomorrow 📋',
            message: '$patientName is due for follow-up with Dr. $doctorName tomorrow ($dateStr). Please confirm slot and pull patient chart.',
            priority: NotificationPriority.normal,
            actionRoute: '/receptionist/queue',
            data: {'patientPhone': patientPhone},
            showLocalBanner: false,
          );

          // Mark notified
          await doc.reference.update({
            'isEmailSent': true,
            'isNotified': true,
            'notifiedAt': FieldValue.serverTimestamp(),
          });
          debugPrint('Multi-role follow-up notifications dispatched for $patientName');
        }
      }
    } catch (e) {
      debugPrint('checkAndSendPendingReminders notice: $e');
    }
  }

  /// Real-time stream of all upcoming follow-up records.
  static Stream<List<Map<String, dynamic>>> streamUpcomingFollowUps() {
    try {
      return FirebaseFirestore.instance
          .collection(collection)
          .snapshots()
          .map((snap) {
        final list = snap.docs.map((d) => d.data()).toList();
        list.sort((a, b) {
          final da = a['followUpDate'] as String? ?? '';
          final db = b['followUpDate'] as String? ?? '';
          return da.compareTo(db);
        });
        return list;
      }).handleError((error) {
        debugPrint('streamUpcomingFollowUps stream notice: $error');
        return <Map<String, dynamic>>[];
      });
    } catch (e) {
      debugPrint('streamUpcomingFollowUps error: $e');
      return Stream.value(<Map<String, dynamic>>[]);
    }
  }
}
