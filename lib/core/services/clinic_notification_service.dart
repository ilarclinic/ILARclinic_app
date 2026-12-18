// ignore_for_file: avoid_print
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../models/notification_item_rx.dart';
import 'fcm_push_relay_service.dart';
import 'firestore_collections.dart';
import 'notification_service.dart';

/// Central notification dispatcher for all ILAR Clinic notification events.
///
/// Every role-aware notification in the app should go through this service
/// so the routing logic (who gets what, when) lives in one place.
class ClinicNotificationService {
  // ─── Low-level dispatcher ────────────────────────────────────────────────

  /// Saves a [NotificationItemRx] to Firestore and optionally shows a
  /// local heads-up banner on the current device (staff only).
  static Future<void> dispatch({
    required String id,
    required String type,
    required String recipientRole,
    required String recipientId,
    required String title,
    required String message,
    NotificationPriority priority = NotificationPriority.normal,
    String? actionRoute,
    Map<String, dynamic>? data,
    bool showLocalBanner = false,
  }) async {
    if ((recipientRole == 'patient' || recipientRole == 'doctor') &&
        recipientId.trim().isEmpty) {
      return;
    }

    final notif = NotificationItemRx(
      id: id,
      recipientRole: recipientRole,
      recipientId: recipientId,
      title: title,
      message: message,
      type: type,
      actionRoute: actionRoute,
      data: data,
      priority: priority,
      createdAt: DateTime.now(),
    );

    try {
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.notifications)
          .doc(id)
          .set(notif.toJson(), SetOptions(merge: true));
    } catch (e) {
      print('ClinicNotificationService.dispatch Firestore error: $e');
    }

    // Trigger background/killed-app push relay via Cloudflare Worker
    try {
      await FcmPushRelayService.sendPushForNotification(
        recipientRole: recipientRole,
        recipientId: recipientId,
        title: title,
        body: message,
        type: type,
        actionRoute: actionRoute,
        data: data,
      );
    } catch (e) {
      print('ClinicNotificationService push relay notice: $e');
    }

    // Note: Remote recipients receive notifications in real-time via their active shell's
    // liveNotificationsStreamProvider listener (DoctorShell, ReceptionistShell, AppShell).
    // Local device banners are not shown here to avoid leaking remote role notifications onto the caller device.
  }

  static String _ts() => DateTime.now().millisecondsSinceEpoch.toString();

  // ─── APPOINTMENT events ───────────────────────────────────────────────────

  /// Patient books appointment → notify Doctor + Receptionist.
  static Future<void> onPatientBooking({
    required String appointmentId,
    required String bookingRef,
    required String patientName,
    required String patientPhone,
    required String doctorId,
    required DateTime appointmentDateTime,
  }) async {
    final dateStr = DateFormat('d MMM, h:mm a').format(appointmentDateTime);

    // Doctor notification
    await dispatch(
      id: 'notif_book_${appointmentId}_doc',
      type: 'booking_request',
      recipientRole: 'doctor',
      recipientId: doctorId,
      title: 'New Booking Request ($bookingRef)',
      message: '$patientName requested an appointment on $dateStr.',
      priority: NotificationPriority.high,
      actionRoute: '/doctor/appointments',
      data: {'appointmentId': appointmentId, 'patientPhone': patientPhone},
      showLocalBanner: false,
    );

    // Receptionist notification
    await dispatch(
      id: 'notif_book_${appointmentId}_recep',
      type: 'booking_request',
      recipientRole: 'receptionist',
      recipientId: 'receptionist',
      title: 'New Online Booking ($bookingRef)',
      message: '$patientName booked with Dr. ${_doctorDisplayName(doctorId)} for $dateStr.',
      priority: NotificationPriority.high,
      actionRoute: '/receptionist/queue',
      data: {'appointmentId': appointmentId, 'patientPhone': patientPhone},
      showLocalBanner: false,
    );

    // Patient local confirmation (shown on the patient's own device only)
    NotificationService().showLocalNotification(
      title: 'Booking Requested',
      body: 'Dr. ${_doctorDisplayName(doctorId)} • $dateStr ($bookingRef)',
      priority: NotificationPriority.normal,
    );
  }

  /// Staff confirms appointment → notify Patient.
  static Future<void> onAppointmentConfirmed({
    required String appointmentId,
    required String bookingRef,
    required String patientPhone,
    required String doctorId,
    required DateTime appointmentDateTime,
  }) async {
    final dateStr = DateFormat('EEE, d MMM · h:mm a').format(appointmentDateTime);
    final notifId = 'notif_confirm_${appointmentId}_${_ts()}';

    await dispatch(
      id: notifId,
      type: 'booking_confirmed',
      recipientRole: 'patient',
      recipientId: patientPhone,
      title: 'Appointment Confirmed',
      message: 'Dr. ${_doctorDisplayName(doctorId)} • $dateStr',
      priority: NotificationPriority.high,
      actionRoute: '/appointments/$appointmentId',
      data: {'appointmentId': appointmentId, 'bookingRef': bookingRef},
      showLocalBanner: false,
    );
  }

  /// Doctor/Staff cancels appointment → notify Patient + Receptionist.
  static Future<void> onAppointmentCancelledByDoctor({
    required String appointmentId,
    required String bookingRef,
    required String patientPhone,
    required String doctorId,
    required DateTime appointmentDateTime,
    String reason = '',
    String? patientName,
  }) async {
    final dateStr = DateFormat('d MMM, h:mm a').format(appointmentDateTime);
    final ts = _ts();

    await dispatch(
      id: 'notif_drcancel_${appointmentId}_$ts',
      type: 'booking_cancelled',
      recipientRole: 'patient',
      recipientId: patientPhone,
      title: 'Appointment Cancelled',
      message: 'Dr. ${_doctorDisplayName(doctorId)} • $dateStr'
          '${reason.isNotEmpty ? ' ($reason)' : ' • Tap to rebook'}',
      priority: NotificationPriority.high,
      actionRoute: '/appointments',
      data: {'appointmentId': appointmentId, 'reason': reason},
      showLocalBanner: false,
    );

    // Receptionist desk update so freed slot & patient follow-up are tracked
    await dispatch(
      id: 'notif_drcancel_${appointmentId}_recep_$ts',
      type: 'booking_cancelled',
      recipientRole: 'receptionist',
      recipientId: 'receptionist',
      title: 'Doctor Cancelled Booking ($bookingRef)',
      message: 'Dr. ${_doctorDisplayName(doctorId)} cancelled ${patientName ?? 'patient'}\'s slot on $dateStr.'
          '${reason.isNotEmpty ? ' Reason: $reason.' : ''}',
      priority: NotificationPriority.high,
      actionRoute: '/receptionist/appointments',
      data: {
        'appointmentId': appointmentId,
        'bookingRef': bookingRef,
        'doctorId': doctorId,
      },
      showLocalBanner: false,
    );
  }

  /// Patient cancels their own appointment → notify Doctor + Receptionist.
  static Future<void> onAppointmentCancelledByPatient({
    required String appointmentId,
    required String bookingRef,
    required String patientName,
    required String patientPhone,
    required String doctorId,
    required DateTime appointmentDateTime,
    String reason = '',
  }) async {
    final dateStr = DateFormat('d MMM, h:mm a').format(appointmentDateTime);
    final ts = _ts();

    String normDocId = doctorId.toLowerCase().trim();
    if (normDocId.contains('anuradha')) {
      normDocId = 'anuradha';
    } else if (normDocId.contains('ramprasath')) {
      normDocId = 'ramprasath';
    }

    final targetDoctorIds = normDocId == 'anuradha'
        ? ['anuradha']
        : normDocId == 'ramprasath'
            ? ['ramprasath']
            : ['ramprasath', 'anuradha'];

    // Doctor Notification(s) (High Priority)
    for (final docId in targetDoctorIds) {
      await dispatch(
        id: 'notif_ptcancel_${appointmentId}_doc_${docId}_$ts',
        type: 'booking_cancelled_by_patient',
        recipientRole: 'doctor',
        recipientId: docId,
        title: 'Patient Cancelled Appointment ($bookingRef)',
        message: '$patientName cancelled their appointment ($bookingRef) for $dateStr.'
            '${reason.isNotEmpty ? ' Reason: $reason.' : ''}',
        priority: NotificationPriority.high,
        actionRoute: '/doctor/appointments',
        data: {
          'appointmentId': appointmentId,
          'bookingRef': bookingRef,
          'patientPhone': patientPhone,
          'patientName': patientName,
          'doctorId': docId,
          'cancelReason': reason,
        },
        showLocalBanner: false,
      );
    }

    // Receptionist Notification
    await dispatch(
      id: 'notif_ptcancel_${appointmentId}_recep_$ts',
      type: 'booking_cancelled_by_patient',
      recipientRole: 'receptionist',
      recipientId: 'receptionist',
      title: 'Patient Cancelled Booking ($bookingRef)',
      message: '$patientName cancelled booking $bookingRef with Dr. ${_doctorDisplayName(normDocId)} for $dateStr.'
          '${reason.isNotEmpty ? ' Reason: $reason.' : ''}',
      priority: NotificationPriority.high,
      actionRoute: '/receptionist/appointments',
      data: {
        'appointmentId': appointmentId,
        'bookingRef': bookingRef,
        'patientPhone': patientPhone,
        'patientName': patientName,
        'doctorId': normDocId,
        'cancelReason': reason,
      },
      showLocalBanner: false,
    );
  }

  /// Doctor reschedules appointment → notify Patient + Receptionist.
  static Future<void> onAppointmentRescheduled({
    required String appointmentId,
    required String bookingRef,
    required String patientPhone,
    required String patientName,
    required String doctorId,
    required DateTime newDateTime,
  }) async {
    final dateStr = DateFormat('EEE, d MMM · h:mm a').format(newDateTime);
    final ts = _ts();

    // Patient
    await dispatch(
      id: 'notif_reschedule_${appointmentId}_pt_$ts',
      type: 'booking_rescheduled',
      recipientRole: 'patient',
      recipientId: patientPhone,
      title: 'Appointment Rescheduled',
      message: 'Moved to $dateStr • Dr. ${_doctorDisplayName(doctorId)}',
      priority: NotificationPriority.high,
      actionRoute: '/appointments/$appointmentId',
      data: {'appointmentId': appointmentId, 'newDateTime': newDateTime.toIso8601String()},
      showLocalBanner: false,
    );

    // Receptionist ack
    await dispatch(
      id: 'notif_reschedule_${appointmentId}_recep_$ts',
      type: 'booking_rescheduled',
      recipientRole: 'receptionist',
      recipientId: 'receptionist',
      title: 'Appointment Rescheduled',
      message: 'Dr. ${_doctorDisplayName(doctorId)} rescheduled $patientName\'s booking to $dateStr.',
      priority: NotificationPriority.normal,
      actionRoute: '/receptionist/appointments',
      data: {'appointmentId': appointmentId},
      showLocalBanner: false,
    );
  }

  // ─── PRESCRIPTION events ──────────────────────────────────────────────────

  /// Doctor issues prescription → notify Patient (only when sent to patient)
  /// + Receptionist (when billing enabled).
  static Future<void> onRxIssued({
    required String prescriptionId,
    required String visitId,
    required String patientName,
    required String patientPhone,
    required String doctorId,
    required String doctorName,
    bool notifyPatient = true,
    bool includeBillingNotification = true,
  }) async {
    final ts = _ts();

    // Patient (only when doctor actually sends Rx to patient via app)
    if (notifyPatient && patientPhone.trim().isNotEmpty) {
      await dispatch(
        id: 'notif_rx_${prescriptionId}_pt_$ts',
        type: 'rx_issued',
        recipientRole: 'patient',
        recipientId: patientPhone,
        title: 'Prescription Ready',
        message: 'Dr. $doctorName sent your Rx. Tap to view.',
        priority: NotificationPriority.high,
        actionRoute: '/records',
        data: {'prescriptionId': prescriptionId, 'visitId': visitId},
        showLocalBanner: false,
      );
    }

    // Receptionist (only queue billing alert when billing is enabled for this Rx)
    if (includeBillingNotification) {
      await dispatch(
        id: 'notif_rx_${prescriptionId}_recep_$ts',
        type: 'rx_issued',
        recipientRole: 'receptionist',
        recipientId: 'receptionist',
        title: 'Prescription Issued — Billing Ready',
        message: 'Dr. $doctorName issued Rx for $patientName. Please proceed with billing.',
        priority: NotificationPriority.normal,
        actionRoute: '/receptionist/billing',
        data: {'prescriptionId': prescriptionId, 'visitId': visitId},
        showLocalBanner: false,
      );
    }
  }

  /// Consultation marked complete → notify Patient.
  static Future<void> onConsultationCompleted({
    required String visitId,
    required String patientPhone,
    required String patientName,
    required String doctorName,
  }) async {
    final notifId = 'notif_done_${visitId}_${_ts()}';

    await dispatch(
      id: notifId,
      type: 'consultation_completed',
      recipientRole: 'patient',
      recipientId: patientPhone,
      title: 'Visit Completed',
      message: 'Dr. $doctorName • Check Records for Rx & notes.',
      priority: NotificationPriority.normal,
      actionRoute: '/records',
      data: {'visitId': visitId},
      showLocalBanner: false,
    );
  }

  // ─── WALK-IN / REGISTRATION events ───────────────────────────────────────

  /// Receptionist registers walk-in patient → notify both doctors.
  static Future<void> onWalkInAdded({
    required String patientName,
    required String patientPhone,
    required String doctorId,
    required int tokenNo,
  }) async {
    final ts = _ts();

    await dispatch(
      id: 'notif_walkin_${patientPhone}_doc_$ts',
      type: 'walk_in_added',
      recipientRole: 'doctor',
      recipientId: doctorId,
      title: 'New Walk-In Patient (Token #$tokenNo)',
      message: '$patientName has been registered as a walk-in. Token #$tokenNo is now in queue.',
      priority: NotificationPriority.normal,
      actionRoute: '/doctor/appointments',
      data: {'patientPhone': patientPhone, 'tokenNo': tokenNo},
      showLocalBanner: false,
    );
  }

  /// New patient registers in app (online) → notify Receptionist.
  static Future<void> onNewPatientRegisteredOnline({
    required String patientName,
    required String patientPhone,
  }) async {
    final notifId = 'notif_newreg_${patientPhone}_${_ts()}';

    await dispatch(
      id: notifId,
      type: 'patient_registered_online',
      recipientRole: 'receptionist',
      recipientId: 'receptionist',
      title: 'New Patient Registered Online',
      message: '$patientName (${_formatPhone(patientPhone)}) just created an account on the ILAR Clinic app.',
      priority: NotificationPriority.normal,
      actionRoute: '/receptionist/patients',
      data: {'patientPhone': patientPhone},
      showLocalBanner: false,
    );
  }

  // ─── BILLING events ───────────────────────────────────────────────────────

  /// Doctor creates bill → notify Receptionist.
  static Future<void> onBillCreatedByDoctor({
    required String billId,
    required String patientId,
    required String patientName,
    required String doctorName,
    required double totalAmount,
  }) async {
    final notifId = 'notif_bill_${billId}_${_ts()}';
    final amt = totalAmount.toStringAsFixed(0);

    await dispatch(
      id: notifId,
      type: 'bill_created',
      recipientRole: 'receptionist',
      recipientId: 'receptionist',
      title: 'New Bill Created by Doctor',
      message: '$doctorName created bill $billId for $patientName (₹$amt).',
      priority: NotificationPriority.normal,
      actionRoute: '/receptionist/billing',
      data: {'billId': billId, 'patientId': patientId},
      showLocalBanner: false,
    );
  }

  /// Doctor approves receptionist bill → notify Receptionist.
  static Future<void> onBillApproved({
    required String billId,
    required String patientId,
    required String patientName,
    required String doctorName,
  }) async {
    final notifId = 'notif_approved_${billId}_${_ts()}';

    await dispatch(
      id: notifId,
      type: 'bill_approved',
      recipientRole: 'receptionist',
      recipientId: 'receptionist',
      title: 'Bill Approved ✅',
      message: '$doctorName approved bill $billId for $patientName.',
      priority: NotificationPriority.normal,
      actionRoute: '/receptionist/billing',
      data: {'billId': billId, 'patientId': patientId},
      showLocalBanner: false,
    );
  }

  /// Doctor rejects receptionist bill → notify Receptionist.
  static Future<void> onBillRejected({
    required String billId,
    required String patientId,
    required String patientName,
    required String doctorName,
    required String reason,
  }) async {
    final notifId = 'notif_rejected_${billId}_${_ts()}';

    await dispatch(
      id: notifId,
      type: 'bill_rejected',
      recipientRole: 'receptionist',
      recipientId: 'receptionist',
      title: 'Bill Rejected ❌',
      message: '$doctorName rejected bill $billId for $patientName: "$reason"',
      priority: NotificationPriority.normal,
      actionRoute: '/receptionist/billing',
      data: {'billId': billId, 'patientId': patientId, 'reason': reason},
      showLocalBanner: false,
    );
  }

  /// Receptionist sends bill for doctor review → notify both Doctors.
  static Future<void> onBillReviewRequest({
    required String billId,
    required String patientId,
    required String patientName,
    required double totalAmount,
  }) async {
    final ts = _ts();
    final amt = totalAmount.toStringAsFixed(0);

    // Ramprasath
    await dispatch(
      id: 'notif_review_${billId}_ram_$ts',
      type: 'bill_review_request',
      recipientRole: 'doctor',
      recipientId: 'ramprasath',
      title: 'Bill Review Needed 🔍',
      message: 'Reception sent bill $billId for $patientName (₹$amt) for your review.',
      priority: NotificationPriority.high,
      actionRoute: '/doctor/patients',
      data: {'billId': billId, 'patientId': patientId},
      showLocalBanner: false,
    );

    // Anuradha
    await dispatch(
      id: 'notif_review_${billId}_anu_$ts',
      type: 'bill_review_request',
      recipientRole: 'doctor',
      recipientId: 'anuradha',
      title: 'Bill Review Needed 🔍',
      message: 'Reception sent bill $billId for $patientName (₹$amt) for your review.',
      priority: NotificationPriority.high,
      actionRoute: '/doctor/patients',
      data: {'billId': billId, 'patientId': patientId},
      showLocalBanner: false,
    );
  }

  /// Doctor sends a bill to the patient app → notify Patient.
  static Future<void> onBillSentToPatient({
    required String billId,
    required String patientId,
    required String patientPhone,
    required String doctorName,
    required double totalAmount,
  }) async {
    final amt = totalAmount.toStringAsFixed(0);
    await dispatch(
      id: 'notif_bill_sent_${billId}_${_ts()}',
      type: 'bill_sent_to_patient',
      recipientRole: 'patient',
      recipientId: patientPhone,
      title: 'New Bill Available 🧾',
      message:
          'Dr. $doctorName shared bill $billId (₹$amt). Tap to view or download PDF.',
      priority: NotificationPriority.normal,
      actionRoute: '/records?tab=1',
      data: {'billId': billId, 'patientId': patientId},
      showLocalBanner: false,
    );
  }

  /// Bill marked as paid → notify Patient + both Doctors.
  static Future<void> onBillPaid({
    required String billId,
    required String patientId,
    required String patientPhone,
    required String patientName,
    required double totalAmount,
    required String paymentMethod,
  }) async {
    final ts = _ts();
    final amt = totalAmount.toStringAsFixed(0);

    // Patient
    await dispatch(
      id: 'notif_paid_${billId}_pt_$ts',
      type: 'bill_paid',
      recipientRole: 'patient',
      recipientId: patientPhone,
      title: 'Payment Recorded ✅',
      message: 'Payment of ₹$amt for bill $billId has been recorded via ${paymentMethod.toUpperCase()}. Thank you!',
      priority: NotificationPriority.normal,
      actionRoute: '/records',
      data: {'billId': billId},
      showLocalBanner: false,
    );

    // Doctor (Ramprasath)
    await dispatch(
      id: 'notif_paid_${billId}_ram_$ts',
      type: 'bill_marked_paid',
      recipientRole: 'doctor',
      recipientId: 'ramprasath',
      title: 'Bill Paid',
      message: 'Bill $billId for $patientName (₹$amt) has been marked as paid via ${paymentMethod.toUpperCase()}.',
      priority: NotificationPriority.normal,
      actionRoute: '/doctor/patients',
      data: {'billId': billId, 'patientId': patientId},
      showLocalBanner: false,
    );

    // Doctor (Anuradha)
    await dispatch(
      id: 'notif_paid_${billId}_anu_$ts',
      type: 'bill_marked_paid',
      recipientRole: 'doctor',
      recipientId: 'anuradha',
      title: 'Bill Paid',
      message: 'Bill $billId for $patientName (₹$amt) has been marked as paid via ${paymentMethod.toUpperCase()}.',
      priority: NotificationPriority.normal,
      actionRoute: '/doctor/patients',
      data: {'billId': billId, 'patientId': patientId},
      showLocalBanner: false,
    );
  }

  // ─── DOCTOR UNAVAILABILITY & PHARMACY events ────────────────────────────

  /// Doctor marks date(s) unavailable → broadcast to Patients + notify affected booked Patients + notify Receptionists.
  static Future<void> onDoctorMarkedUnavailable({
    required String doctorId,
    required String doctorName,
    required List<String> dates,
    required String reason,
    List<({String appointmentId, String bookingRef, String patientPhone, String patientName, String dateStr})>
        affectedBookings = const [],
  }) async {
    final ts = _ts();
    final datesLabel = dates.join(', ');
    final cleanReason = reason.trim().isNotEmpty ? reason.trim() : 'OPD closed';

    // 1. Broadcast to all Patients
    await dispatch(
      id: 'notif_unavail_${doctorId}_pt_all_$ts',
      type: 'doctor_unavailable',
      recipientRole: 'patient',
      recipientId: 'all',
      title: '$doctorName Unavailable ($datesLabel)',
      message:
          '$doctorName will not be available for consultation on $datesLabel ($cleanReason). Please choose another date.',
      priority: NotificationPriority.high,
      actionRoute: '/book',
      data: {
        'doctorId': doctorId,
        'dates': dates,
        'reason': cleanReason,
      },
      showLocalBanner: false,
    );

    // 2. Targeted high-priority alert to any patient with an existing booking on those date(s)
    for (final b in affectedBookings) {
      if (b.patientPhone.trim().isEmpty) continue;
      await dispatch(
        id: 'notif_unavail_${doctorId}_pt_${b.appointmentId}_$ts',
        type: 'doctor_unavailable_booking',
        recipientRole: 'patient',
        recipientId: b.patientPhone,
        title: 'Doctor Unavailable on Your Visit Date',
        message:
            '$doctorName is unavailable on ${b.dateStr} ($cleanReason). Your booking (${b.bookingRef}) may need rescheduling.',
        priority: NotificationPriority.critical,
        actionRoute: '/appointments/${b.appointmentId}',
        data: {
          'appointmentId': b.appointmentId,
          'bookingRef': b.bookingRef,
          'doctorId': doctorId,
        },
        showLocalBanner: false,
      );
    }

    // 3. Receptionist desk alert
    final affectedNote = affectedBookings.isNotEmpty
        ? ' ${affectedBookings.length} existing booking(s) affected.'
        : '';
    await dispatch(
      id: 'notif_unavail_${doctorId}_recep_$ts',
      type: 'doctor_unavailable',
      recipientRole: 'receptionist',
      recipientId: 'receptionist',
      title: 'OPD Blocked: $doctorName ($datesLabel)',
      message:
          '$doctorName marked unavailable on $datesLabel ($cleanReason).$affectedNote',
      priority: NotificationPriority.high,
      actionRoute: '/receptionist/appointments',
      data: {
        'doctorId': doctorId,
        'dates': dates,
        'affectedCount': affectedBookings.length,
      },
      showLocalBanner: false,
    );
  }

  /// Doctor reopens a previously blocked date → notify Receptionist.
  static Future<void> onDoctorReopenedDate({
    required String doctorId,
    required String doctorName,
    required String date,
  }) async {
    final ts = _ts();
    await dispatch(
      id: 'notif_reopen_${doctorId}_${date}_recep_$ts',
      type: 'doctor_available',
      recipientRole: 'receptionist',
      recipientId: 'receptionist',
      title: 'OPD Reopened: $doctorName ($date)',
      message: '$doctorName is now available for bookings on $date.',
      priority: NotificationPriority.normal,
      actionRoute: '/receptionist/appointments',
      data: {'doctorId': doctorId, 'date': date},
      showLocalBanner: false,
    );
  }

  /// Pharmacy medicine hits low stock or out of stock → notify both Doctors + Receptionists.
  static Future<void> onPharmacyStockAlert({
    required String medicineId,
    required String medicineName,
    required int currentStock,
    required int lowStockThreshold,
  }) async {
    final ts = _ts();
    final isOutOfStock = currentStock <= 0;
    final title = isOutOfStock
        ? 'Out of Stock: $medicineName'
        : 'Low Stock: $medicineName';
    final message = isOutOfStock
        ? '$medicineName is out of stock (0 remaining). Please reorder immediately.'
        : '$medicineName is running low ($currentStock left, threshold $lowStockThreshold).';
    final priority =
        isOutOfStock ? NotificationPriority.critical : NotificationPriority.high;

    for (final docId in ['ramprasath', 'anuradha']) {
      await dispatch(
        id: 'notif_stock_${medicineId}_doc_${docId}_$ts',
        type: isOutOfStock ? 'pharmacy_out_of_stock' : 'pharmacy_low_stock',
        recipientRole: 'doctor',
        recipientId: docId,
        title: title,
        message: message,
        priority: priority,
        actionRoute: '/doctor/pharmacy',
        data: {'medicineId': medicineId, 'stock': currentStock},
        showLocalBanner: false,
      );
    }

    await dispatch(
      id: 'notif_stock_${medicineId}_recep_$ts',
      type: isOutOfStock ? 'pharmacy_out_of_stock' : 'pharmacy_low_stock',
      recipientRole: 'receptionist',
      recipientId: 'receptionist',
      title: title,
      message: message,
      priority: priority,
      actionRoute: '/receptionist',
      data: {'medicineId': medicineId, 'stock': currentStock},
      showLocalBanner: false,
    );
  }

  // ─── BELL events ─────────────────────────────────────────────────────────

  /// Doctor rings call bell → notify Receptionist (critical priority).
  static Future<void> onBellCall({
    required String doctorId,
    required String doctorName,
  }) async {
    final notifId = 'notif_bell_${doctorId}_${_ts()}';

    await dispatch(
      id: notifId,
      type: 'bell_call',
      recipientRole: 'receptionist',
      recipientId: 'receptionist',
      title: 'Call Bell 🔔 — $doctorName',
      message: 'Dr. $doctorName is calling. Please attend the consultation room.',
      priority: NotificationPriority.critical,
      actionRoute: '/receptionist',
      data: {'doctorId': doctorId},
      showLocalBanner: false,
    );
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────

  static String _doctorDisplayName(String doctorId) {
    if (doctorId == 'ramprasath') return 'Ramprasath';
    if (doctorId == 'anuradha') return 'Anuradha';
    return doctorId;
  }

  static String _formatPhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length >= 10) {
      return digits.substring(digits.length - 10);
    }
    return phone;
  }
}
