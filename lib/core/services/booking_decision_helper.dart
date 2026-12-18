import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/appointments_provider.dart';
import 'clinic_notification_service.dart';

/// Shared helper to synchronize appointment Accept/Reject actions across
/// Doctor, Receptionist, and Patient portals in real time.
class BookingDecisionHelper {
  BookingDecisionHelper._();

  static String resolveAppointmentId({
    required String visitId,
    String? appointmentId,
  }) {
    if (appointmentId != null && appointmentId.isNotEmpty) {
      return appointmentId;
    }
    if (visitId.startsWith('visit_')) {
      return visitId.replaceFirst('visit_', '');
    }
    return visitId;
  }

  /// Accepts a booked appointment:
  /// 1. Moves the visit to `waiting` via [setVisitWaiting] (synced to Doctor & Receptionist).
  /// 2. Confirms the corresponding `/appointments/{aptId}` document and notifies the Patient.
  static Future<void> acceptBooking(
    WidgetRef ref, {
    required String visitId,
    String? appointmentId,
    required String patientPhone,
    required String patientName,
    required String doctorId,
    DateTime? slotStart,
    required Future<void> Function() setVisitWaiting,
  }) async {
    await setVisitWaiting();

    final aptId = resolveAppointmentId(
      visitId: visitId,
      appointmentId: appointmentId,
    );
    await ref.read(appointmentsProvider.notifier).confirmAppointment(
          aptId,
          patientPhone: patientPhone,
          patientName: patientName,
          doctorId: doctorId,
          appointmentDateTime: slotStart,
        );
  }

  /// Rejects / cancels a booked or waiting appointment:
  /// 1. Cancels the visit via [cancelVisit] (synced to Doctor & Receptionist).
  /// 2. Updates `/appointments/{aptId}` as rejected/cancelled and notifies the Patient.
  static Future<void> rejectBooking(
    WidgetRef ref, {
    required String visitId,
    String? appointmentId,
    required String patientPhone,
    required String patientName,
    required String doctorId,
    required String visitDate,
    DateTime? slotStart,
    required String reason,
    required Future<void> Function() cancelVisit,
  }) async {
    await cancelVisit();

    final aptDate = slotStart ?? DateTime.tryParse(visitDate) ?? DateTime.now();
    final aptId = resolveAppointmentId(
      visitId: visitId,
      appointmentId: appointmentId,
    );

    if (aptId.isNotEmpty) {
      await ref.read(appointmentsProvider.notifier).rejectAppointmentByDoctor(
            aptId,
            reason: reason,
            patientPhone: patientPhone,
            doctorId: doctorId,
            appointmentDateTime: aptDate,
            bookingRef: aptId,
          );
    } else {
      await ClinicNotificationService.onAppointmentCancelledByDoctor(
        appointmentId: visitId,
        bookingRef: visitId,
        patientPhone: patientPhone,
        doctorId: doctorId,
        appointmentDateTime: aptDate,
        reason: reason,
      );
    }
  }
}
