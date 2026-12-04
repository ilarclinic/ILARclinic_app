import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/appointment_model.dart';
import '../services/appointment_reminder_service.dart';
import '../services/brevo_email_service.dart';
import '../services/clinic_notification_service.dart';
import '../services/firestore_collections.dart';

class AppointmentsNotifier extends StateNotifier<List<Appointment>> {
  int _nextRefSeq = 1001;
  StreamSubscription? _firestoreSub;

  AppointmentsNotifier() : super([]);

  @override
  void dispose() {
    _firestoreSub?.cancel();
    super.dispose();
  }

  /// Generates the next sequential clinical booking reference (e.g. ICA1001, ICA1002).
  String generateNextBookingRef() {
    int maxNum = _nextRefSeq - 1;
    final regex = RegExp(r'^ICA(\d+)$');
    for (final apt in state) {
      final match = regex.firstMatch(apt.bookingRef);
      if (match != null) {
        final val = int.tryParse(match.group(1)!) ?? 0;
        if (val > maxNum) {
          maxNum = val;
        }
      }
    }
    final nextNum = maxNum >= 1000 ? maxNum + 1 : 1001;
    _nextRefSeq = nextNum + 1;
    return 'ICA$nextNum';
  }

  List<Appointment> get currentAppointments {
    final now = DateTime.now();
    return state.where((a) {
      final isUpcoming = a.dateTime.isAfter(now.subtract(const Duration(hours: 2)));
      final isActiveStatus = a.status == AppointmentStatus.confirmed ||
          a.status == AppointmentStatus.pending;
      return isUpcoming && isActiveStatus;
    }).toList()
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
  }

  List<Appointment> get pastAppointments {
    final now = DateTime.now();
    return state.where((a) {
      final isPast = a.dateTime.isBefore(now.subtract(const Duration(hours: 2)));
      final isClosedStatus = a.status == AppointmentStatus.completed ||
          a.status == AppointmentStatus.cancelled ||
          a.status == AppointmentStatus.noShow;
      return isPast || isClosedStatus;
    }).toList()
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
  }

  Appointment? get activeAppointment {
    final curr = currentAppointments;
    return curr.isNotEmpty ? curr.first : null;
  }

  void clear() {
    _firestoreSub?.cancel();
    _firestoreSub = null;
    state = [];
  }

  /// Loads patient appointments directly and exclusively from Cloud Firestore by phone.
  /// Sets up a real-time snapshot stream so only live Firestore data is displayed.
  Future<void> loadForPatient(String rawPhone) async {
    final cleanDigits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanDigits.isEmpty) {
      clear();
      return;
    }

    final last10 = cleanDigits.length >= 10
        ? cleanDigits.substring(cleanDigits.length - 10)
        : cleanDigits;
    final e164 = '+91$last10';

    try {
      final query = await FirebaseFirestore.instance
          .collection(FirestoreCollections.appointments)
          .get();

      final firestoreApts = <Appointment>[];

      for (final doc in query.docs) {
        final data = doc.data();
        final pPhone = (data['patientPhone'] as String? ?? '').replaceAll(RegExp(r'[^0-9]'), '');
        final matches = (last10.length >= 10 && (pPhone.endsWith(last10) || pPhone == last10)) ||
            (data['patientPhone'] == e164);
        if (matches) {
          final apt = Appointment.fromJson(data);
          firestoreApts.add(apt);
        }
      }

      firestoreApts.sort((a, b) => b.dateTime.compareTo(a.dateTime));
      state = firestoreApts;
      debugPrint('Loaded ${firestoreApts.length} live appointments from Firestore for $e164');

      // Schedule reminders for future active appointments
      final now = DateTime.now();
      for (final apt in firestoreApts) {
        if (apt.dateTime.isAfter(now) &&
            (apt.status == AppointmentStatus.confirmed ||
                apt.status == AppointmentStatus.pending)) {
          AppointmentReminderService.scheduleAllReminders(
            appointment: apt,
            remindersEnabled: true,
          );
        }
      }
    } catch (e) {
      debugPrint('loadForPatient error: $e');
    }

    // Attach real-time Firestore stream listener (updates strictly from Firestore)
    try {
      _firestoreSub?.cancel();
      _firestoreSub = FirebaseFirestore.instance
          .collection(FirestoreCollections.appointments)
          .snapshots()
          .listen((snapshot) {
        final updatedList = <Appointment>[];
        for (final doc in snapshot.docs) {
          final data = doc.data();
          final pPhone = (data['patientPhone'] as String? ?? '').replaceAll(RegExp(r'[^0-9]'), '');
          final matches = (last10.length >= 10 && (pPhone.endsWith(last10) || pPhone == last10)) ||
              (data['patientPhone'] == e164);
          if (matches) {
            updatedList.add(Appointment.fromJson(data));
          }
        }
        updatedList.sort((a, b) => b.dateTime.compareTo(a.dateTime));
        state = updatedList;
      }, onError: (e) {
        debugPrint('Appointments snapshot error: $e');
      });
    } catch (e) {
      debugPrint('Appointments snapshot attach error: $e');
    }
  }

  void addAppointment(Appointment appointment) {
    state = [appointment, ...state];
    _persistAppointmentToFirestore(appointment);
    // Asynchronously send booking alert email via Brevo to ilarclinic@gmail.com
    BrevoEmailService.sendNewBookingAlert(appointment);

    // Dispatch role-aware notifications via central service
    ClinicNotificationService.onPatientBooking(
      appointmentId: appointment.id,
      bookingRef: appointment.bookingRef,
      patientName: appointment.patientName,
      patientPhone: appointment.patientPhone,
      doctorId: appointment.doctor.id,
      appointmentDateTime: appointment.dateTime,
    );

    // Schedule 4-stage reminder sequence (24h, 12h, 3h, 30m)
    AppointmentReminderService.scheduleAllReminders(
      appointment: appointment,
      remindersEnabled: true,
    );
  }

  Future<void> _persistAppointmentToFirestore(Appointment a) async {
    final cleanDigits = a.patientPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final last10 = cleanDigits.length >= 10
        ? cleanDigits.substring(cleanDigits.length - 10)
        : cleanDigits;
    final normalizedPhone = '+91$last10';
    final dateStr = DateFormat('yyyy-MM-dd').format(a.dateTime);

    try {
      // 1. Save to /appointments
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.appointments)
          .doc(a.id)
          .set({
        'id': a.id,
        'bookingRef': a.bookingRef,
        'doctorId': a.doctor.id,
        'doctorName': a.doctor.name,
        'specialty': a.doctor.specialty,
        'dateTime': a.dateTime.toIso8601String(),
        'locationName': a.locationName,
        'locationAddress': a.locationAddress,
        'reasonForVisit': a.reasonForVisit,
        'status': a.status.name,
        'cancelReason': a.cancelReason,
        'hasPrescription': a.hasPrescription,
        'patientName': a.patientName,
        'patientPhone': normalizedPhone,
        'createdAt': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));

      // Look up user/patient profile if possible to populate age and gender accurately
      String ageLabel = '';
      String gender = '';
      try {
        final userQuery = await FirebaseFirestore.instance
            .collection(FirestoreCollections.users)
            .get();
        for (final doc in userQuery.docs) {
          final data = doc.data();
          final p = (data['phone'] as String? ?? '').replaceAll(RegExp(r'[^0-9]'), '');
          if (p.contains(last10) || data['phone'] == normalizedPhone) {
            final dobStr = data['dob'] as String?;
            if (dobStr != null) {
              final dob = DateTime.tryParse(dobStr);
              if (dob != null) {
                final calculatedAge = DateTime.now().year - dob.year;
                ageLabel = '$calculatedAge yrs';
              }
            }
            final g = data['gender'] as String?;
            if (g != null && g.isNotEmpty) {
              gender = '${g[0].toUpperCase()}${g.substring(1)}';
            }
            break;
          }
        }
      } catch (_) {}

      // 2. Mirror into /visits so Receptionist and Doctor see it immediately
      final visitId = 'visit_${a.id}';
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.visits)
          .doc(visitId)
          .set({
        'id': visitId,
        'patientId': normalizedPhone,
        'patientName': a.patientName,
        'phone': normalizedPhone,
        'ageLabel': ageLabel,
        'gender': gender,
        'doctorId': a.doctor.id,
        'doctorName': a.doctor.name,
        'date': dateStr,
        'source': 'online',
        'appointmentId': a.id,
        'slotStart': a.dateTime.toIso8601String(),
        'tokenNo': 0,
        'status': 'booked',
        'isUrgent': false,
        'reason': a.reasonForVisit ?? 'Online Booking (${a.bookingRef})',
        'cancelReason': a.cancelReason,
        'createdBy': 'patient_app',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Appointments Firestore sync notice: $e');
    }
  }

  Future<void> confirmAppointment(
    String id, {
    Appointment? existingAppointment,
    String? patientPhone,
    String? patientName,
    String? doctorId,
    DateTime? appointmentDateTime,
    String? bookingRef,
  }) async {
    // 1. Update in-memory state if present
    state = [
      for (final a in state)
        if (a.id == id)
          a.copyWith(status: AppointmentStatus.confirmed)
        else
          a,
    ];

    // 2. Resolve target appointment reliably
    var targetApt = existingAppointment ??
        state.where((a) => a.id == id).firstOrNull;

    if (targetApt == null) {
      try {
        final docSnap = await FirebaseFirestore.instance
            .collection(FirestoreCollections.appointments)
            .doc(id)
            .get();
        if (docSnap.exists && docSnap.data() != null) {
          targetApt = Appointment.fromJson(docSnap.data()!);
        }
      } catch (e) {
        debugPrint('Fetch target appointment for confirmation notice: $e');
      }
    }

    // 3. Immediately dispatch Patient in-app notification in dedicated try-catch
    final effPhone = targetApt?.patientPhone ?? patientPhone ?? '';
    final effDocId = targetApt?.doctor.id ?? doctorId ?? 'ramprasath';
    final effDateTime = targetApt?.dateTime ?? appointmentDateTime ?? DateTime.now();
    final effBookingRef = targetApt?.bookingRef ?? bookingRef ?? id;

    if (effPhone.isNotEmpty) {
      try {
        await ClinicNotificationService.onAppointmentConfirmed(
          appointmentId: id,
          bookingRef: effBookingRef,
          patientPhone: effPhone,
          doctorId: effDocId,
          appointmentDateTime: effDateTime,
        );
        debugPrint('In-app confirmation notification dispatched to patient $effPhone');
      } catch (e) {
        debugPrint('ClinicNotificationService confirmation notice: $e');
      }
    }

    // Schedule 4-stage reminder sequence if target appointment is fully resolved
    if (targetApt != null) {
      try {
        AppointmentReminderService.scheduleAllReminders(
          appointment: targetApt,
          remindersEnabled: true,
        );
      } catch (e) {
        debugPrint('AppointmentReminderService confirmation notice: $e');
      }
    }

    // 4. Update Firestore appointments collection safely
    try {
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.appointments)
          .doc(id)
          .set({
        'status': AppointmentStatus.confirmed.name,
        'confirmedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      final visitId = 'visit_$id';
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.visits)
          .doc(visitId)
          .set({
        'status': 'waiting',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      debugPrint('Appointment $id confirmed in Firestore');
    } catch (e) {
      debugPrint('Confirm appointment Firestore notice: $e');
    }
  }

  Future<void> cancelAppointment(
    String id, {
    String? reason,
    Appointment? existingAppointment,
  }) async {
    final effectiveReason = reason ?? 'Cancelled by patient';

    // 1. Resolve target appointment reliably
    var targetApt = existingAppointment ??
        state.where((a) => a.id == id).firstOrNull;
    if (targetApt == null) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection(FirestoreCollections.appointments)
            .doc(id)
            .get();
        if (doc.exists && doc.data() != null) {
          targetApt = Appointment.fromJson(doc.data()!);
        }
      } catch (e) {
        debugPrint('Fetch target appointment for cancel notice notice: $e');
      }
    }

    // 2. Optimistically update local memory state
    state = [
      for (final a in state)
        if (a.id == id)
          a.copyWith(
            status: AppointmentStatus.cancelled,
            cancelReason: effectiveReason,
          )
        else
          a,
    ];

    // 3. Immediately dispatch Brevo Email and In-App Notifications
    // Wrapped in dedicated try-catches so nothing in Firestore can ever block alerts!
    if (targetApt != null) {
      try {
        // Send Brevo email notification to ilarclinic@gmail.com
        BrevoEmailService.sendCancellationAlert(
          appointment: targetApt,
          reason: effectiveReason,
          cancelledBy: 'Patient',
        );
        debugPrint('Brevo cancellation alert dispatched for ${targetApt.bookingRef}');
      } catch (e) {
        debugPrint('Brevo cancellation email error: $e');
      }

      try {
        // Resolve doctor ID with robust fallback
        final doctorId = targetApt.doctor.id.isNotEmpty
            ? targetApt.doctor.id
            : (targetApt.doctor.name.toLowerCase().contains('anuradha')
                ? 'anuradha'
                : 'ramprasath');

        // Dispatch in-app notification to Doctor & Receptionist
        await ClinicNotificationService.onAppointmentCancelledByPatient(
          appointmentId: targetApt.id,
          bookingRef: targetApt.bookingRef,
          patientName: targetApt.patientName,
          patientPhone: targetApt.patientPhone,
          doctorId: doctorId,
          appointmentDateTime: targetApt.dateTime,
          reason: effectiveReason,
        );
        debugPrint('In-app cancellation notifications dispatched for ${targetApt.bookingRef}');
      } catch (e) {
        debugPrint('ClinicNotificationService cancellation error: $e');
      }
    } else {
      debugPrint('WARNING: targetApt not resolved for appointment cancellation $id');
    }

    // 4. Update Firestore appointments collection safely
    try {
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.appointments)
          .doc(id)
          .set({
        'status': AppointmentStatus.cancelled.name,
        'cancelReason': effectiveReason,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      debugPrint('Appointment $id updated to cancelled in Firestore');
    } catch (e) {
      debugPrint('Appointment Firestore cancellation error: $e');
    }

    // 5. Update mirrored visit safely (ignore if doesn't exist)
    try {
      final visitId = 'visit_$id';
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.visits)
          .doc(visitId)
          .set({
        'status': 'cancelled',
        'cancelReason': effectiveReason,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Mirrored visit Firestore cancellation notice (safe to ignore): $e');
    }

    // 6. Cancel pending local reminders
    try {
      await AppointmentReminderService.cancelAllReminders(id);
    } catch (e) {
      debugPrint('Cancel reminders error: $e');
    }
  }

  Future<void> rescheduleAppointment({
    required String id,
    required DateTime newDateTime,
  }) async {
    final targetApt = state.where((a) => a.id == id).firstOrNull;
    if (targetApt == null) return;
    final oldDateTime = targetApt.dateTime;

    state = [
      for (final a in state)
        if (a.id == id) a.copyWith(dateTime: newDateTime) else a,
    ];

    try {
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.appointments)
          .doc(id)
          .update({
        'dateTime': newDateTime.toIso8601String(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Update mirrored visit
      final visitId = 'visit_$id';
      final dateStr = DateFormat('yyyy-MM-dd').format(newDateTime);
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.visits)
          .doc(visitId)
          .update({
        'date': dateStr,
        'slotStart': newDateTime.toIso8601String(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Cancel old reminders and schedule new ones
      await AppointmentReminderService.scheduleAllReminders(
        appointment: targetApt.copyWith(dateTime: newDateTime),
        remindersEnabled: true,
      );

      // Send Brevo email to clinic
      BrevoEmailService.sendRescheduleAlert(
        appointment: targetApt,
        oldDateTime: oldDateTime,
        newDateTime: newDateTime,
      );

      // Send in-app notifications
      await ClinicNotificationService.onAppointmentRescheduled(
        appointmentId: targetApt.id,
        bookingRef: targetApt.bookingRef,
        patientPhone: targetApt.patientPhone,
        patientName: targetApt.patientName,
        doctorId: targetApt.doctor.id,
        newDateTime: newDateTime,
      );
      debugPrint('Appointment $id rescheduled to $newDateTime');
    } catch (e) {
      debugPrint('rescheduleAppointment notice: $e');
    }
  }
}

final appointmentsProvider =
    StateNotifierProvider<AppointmentsNotifier, List<Appointment>>((ref) {
  return AppointmentsNotifier();
});
