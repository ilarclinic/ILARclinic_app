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
import '../services/notification_service.dart';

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
    return state.where((a) => a.isEffectivelyUpcoming(now: now)).toList()
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
  }

  List<Appointment> get pastAppointments {
    final now = DateTime.now();
    return state.where((a) => a.isEffectivelyPast(now: now)).toList()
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

      // Schedule reminders for future accepted (confirmed) appointments
      _syncRemindersForPatientList(firestoreApts);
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
        _syncRemindersForPatientList(updatedList);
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

    // Sync reminder schedule (active once confirmed: 24h, 12h, 6h, 1h, 30m)
    AppointmentReminderService.scheduleAllReminders(
      appointment: appointment,
      remindersEnabled: true,
    );
  }

  void _syncRemindersForPatientList(List<Appointment> appointments) {
    final now = DateTime.now();
    for (final apt in appointments) {
      if (apt.dateTime.isAfter(now) &&
          apt.status == AppointmentStatus.confirmed) {
        AppointmentReminderService.scheduleAllReminders(
          appointment: apt,
          remindersEnabled: true,
        );
      } else {
        AppointmentReminderService.cancelAllReminders(apt.id);
      }
    }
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
        'mapUrl': a.mapUrl,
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

  Future<String> _resolvePatientPhone({
    required String appointmentId,
    Appointment? targetApt,
    String? fallbackPhone,
  }) async {
    final fromApt = targetApt?.patientPhone.trim() ?? '';
    if (fromApt.isNotEmpty) return fromApt;

    final fromArg = fallbackPhone?.trim() ?? '';
    if (fromArg.isNotEmpty) return fromArg;

    // Fallback: look up mirrored visit doc, then patient doc if needed
    try {
      for (final visitDocId in ['visit_$appointmentId', appointmentId]) {
        final vSnap = await FirebaseFirestore.instance
            .collection(FirestoreCollections.visits)
            .doc(visitDocId)
            .get();
        if (vSnap.exists && vSnap.data() != null) {
          final vData = vSnap.data()!;
          final vPhone = (vData['phone'] as String? ?? '').trim();
          if (vPhone.isNotEmpty) return vPhone;

          final patientId = (vData['patientId'] as String? ?? '').trim();
          if (patientId.isNotEmpty) {
            final pSnap = await FirebaseFirestore.instance
                .collection(FirestoreCollections.patients)
                .doc(patientId)
                .get();
            final pPhone = (pSnap.data()?['phone'] as String? ?? '').trim();
            if (pPhone.isNotEmpty) return pPhone;
          }
        }
      }
    } catch (e) {
      debugPrint('Patient phone fallback lookup notice: $e');
    }
    return '';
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
    final effPhone = await _resolvePatientPhone(
      appointmentId: id,
      targetApt: targetApt,
      fallbackPhone: patientPhone,
    );
    final effDocId = (targetApt?.doctor.id ?? '').isNotEmpty
        ? targetApt!.doctor.id
        : ((doctorId ?? '').isNotEmpty ? doctorId! : 'ramprasath');
    final effDateTime = targetApt?.dateTime ?? appointmentDateTime ?? DateTime.now();
    final effBookingRef = (targetApt?.bookingRef ?? '').isNotEmpty
        ? targetApt!.bookingRef
        : ((bookingRef ?? '').isNotEmpty ? bookingRef! : id);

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
    } else {
      debugPrint('WARNING: Could not resolve patient phone for appointment confirmation $id');
    }

    if (targetApt != null) {
      try {
        await BrevoEmailService.sendBookingStatusAlert(
          appointment: targetApt,
          statusLabel: 'Confirmed',
        );
      } catch (e) {
        debugPrint('Brevo confirmation email error: $e');
      }
    }

    // Only schedule local patient reminders when running in a patient session
    // so staff devices confirming appointments never receive patient reminders.
    if (targetApt != null && NotificationService().activeRole == 'patient') {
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
        await BrevoEmailService.sendCancellationAlert(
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

  /// Doctor-initiated booking rejection / cancellation.
  /// Marks both /appointments and /visits as cancelled and notifies only the patient.
  Future<void> rejectAppointmentByDoctor(
    String id, {
    required String reason,
    String? patientPhone,
    String? doctorId,
    DateTime? appointmentDateTime,
    String? bookingRef,
  }) async {
    final effectiveReason =
        reason.trim().isNotEmpty ? reason.trim() : 'Doctor unavailable';

    // 1. Update in-memory state if present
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

    // 2. Resolve target appointment metadata
    var targetApt = state.where((a) => a.id == id).firstOrNull;
    if (targetApt == null) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection(FirestoreCollections.appointments)
            .doc(id)
            .get();
        if (doc.exists && doc.data() != null) {
          targetApt = Appointment.fromJson(doc.data()!);
        }
      } catch (_) {}
    }

    final effPhone = await _resolvePatientPhone(
      appointmentId: id,
      targetApt: targetApt,
      fallbackPhone: patientPhone,
    );
    final effDocId = (targetApt?.doctor.id ?? '').isNotEmpty
        ? targetApt!.doctor.id
        : ((doctorId ?? '').isNotEmpty ? doctorId! : 'ramprasath');
    final effDateTime =
        targetApt?.dateTime ?? appointmentDateTime ?? DateTime.now();
    final effRef = (targetApt?.bookingRef ?? '').isNotEmpty
        ? targetApt!.bookingRef
        : ((bookingRef ?? '').isNotEmpty ? bookingRef! : id);

    // 3. Notify Patient + Receptionist + send email to ilarclinic@gmail.com
    if (effPhone.isNotEmpty) {
      try {
        await ClinicNotificationService.onAppointmentCancelledByDoctor(
          appointmentId: id,
          bookingRef: effRef,
          patientPhone: effPhone,
          doctorId: effDocId,
          appointmentDateTime: effDateTime,
          reason: effectiveReason,
          patientName: targetApt?.patientName,
        );
      } catch (e) {
        debugPrint('rejectAppointmentByDoctor notification error: $e');
      }
    } else {
      debugPrint('WARNING: Could not resolve patient phone for appointment rejection $id');
    }

    if (targetApt != null) {
      try {
        await BrevoEmailService.sendCancellationAlert(
          appointment: targetApt,
          reason: effectiveReason,
          cancelledBy: 'Doctor',
        );
      } catch (e) {
        debugPrint('rejectAppointmentByDoctor email error: $e');
      }
    }

    // 4. Update Firestore /appointments and /visits
    try {
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.appointments)
          .doc(id)
          .set({
        'status': AppointmentStatus.cancelled.name,
        'cancelReason': effectiveReason,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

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
      debugPrint('rejectAppointmentByDoctor Firestore notice: $e');
    }

    // 5. Cancel local reminders
    try {
      await AppointmentReminderService.cancelAllReminders(id);
    } catch (_) {}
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
