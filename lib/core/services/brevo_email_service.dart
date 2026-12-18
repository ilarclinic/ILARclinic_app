import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../../receptionist/data/models/bill_rx.dart';
import '../models/appointment_model.dart';

/// Service providing email notifications to the clinic (ilarclinic@gmail.com) via Brevo API
/// or a Cloudflare Worker `/email/send` proxy so secrets never live in the client app.
class BrevoEmailService {
  static const String _apiKey = String.fromEnvironment('BREVO_API_KEY');
  static const String _proxyUrl = String.fromEnvironment(
    'EMAIL_PROXY_URL',
    defaultValue: 'https://brevo.ilarclinic.workers.dev/email/send',
  );
  static const String _senderEmail = 'ilarclinic@gmail.com';
  static const String _senderName = 'ILAR Clinic';
  static const String _adminEmail = 'ilarclinic@gmail.com';

  static http.Client? _testClient;
  static Future<bool> Function({
    required String subject,
    required String htmlBody,
    required String recipientName,
  })? _testInterceptor;

  @visibleForTesting
  static void configureForTest({
    http.Client? client,
    Future<bool> Function({
      required String subject,
      required String htmlBody,
      required String recipientName,
    })? interceptor,
  }) {
    _testClient = client;
    _testInterceptor = interceptor;
  }

  @visibleForTesting
  static void resetTestConfig() {
    _testClient = null;
    _testInterceptor = null;
  }

  /// Sends an email notification to the doctor/clinic when a patient books an appointment.
  static Future<bool> sendNewBookingAlert(Appointment appointment) async {
    final dateFormatted = DateFormat('EEEE, d MMMM yyyy')
        .format(appointment.dateTime);
    final timeFormatted = DateFormat('h:mm a').format(appointment.dateTime);

    final htmlBody =
        '''
<!DOCTYPE html>
<html>
<head>
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif; background-color: #f4f6f8; margin: 0; padding: 20px; }
    .card { background-color: #ffffff; border-radius: 12px; max-width: 560px; margin: 0 auto; padding: 28px; box-shadow: 0 4px 12px rgba(0,0,0,0.06); border: 1px solid #e2e8f0; }
    .badge { display: inline-block; background-color: #FEF3C7; color: #B45309; padding: 4px 10px; border-radius: 6px; font-size: 13px; font-weight: 700; text-transform: uppercase; margin-bottom: 16px; }
    h2 { color: #0F172A; margin: 0 0 16px; font-size: 20px; }
    .info-row { display: flex; justify-content: space-between; padding: 10px 0; border-bottom: 1px solid #f1f5f9; font-size: 14px; }
    .label { color: #64748B; font-weight: 500; }
    .value { color: #0F172A; font-weight: 600; text-align: right; }
    .footer { margin-top: 24px; padding-top: 16px; border-top: 1px dashed #cbd5e1; font-size: 12px; color: #94A3B8; text-align: center; }
  </style>
</head>
<body>
  <div class="card">
    <div class="badge">🔔 Pending Approval</div>
    <h2>New Appointment Request</h2>
    <p style="color: #475569; font-size: 14px; line-height: 1.5; margin-bottom: 20px;">
      A patient has requested an appointment. Please review and accept or reschedule from the ILAR Clinic app.
    </p>

    <div class="info-row">
      <span class="label">Booking Ref:</span>
      <span class="value">${appointment.bookingRef}</span>
    </div>
    <div class="info-row">
      <span class="label">Patient Name:</span>
      <span class="value">${appointment.patientName}</span>
    </div>
    <div class="info-row">
      <span class="label">Patient Phone:</span>
      <span class="value">${appointment.patientPhone}</span>
    </div>
    <div class="info-row">
      <span class="label">Doctor Requested:</span>
      <span class="value">${appointment.doctor.name} (${appointment.doctor.specialty})</span>
    </div>
    <div class="info-row">
      <span class="label">Date:</span>
      <span class="value">$dateFormatted</span>
    </div>
    <div class="info-row">
      <span class="label">Time Slot:</span>
      <span class="value">$timeFormatted</span>
    </div>
    ${appointment.reasonForVisit != null && appointment.reasonForVisit!.isNotEmpty ? '''
    <div class="info-row">
      <span class="label">Reason for Visit:</span>
      <span class="value">${appointment.reasonForVisit}</span>
    </div>
    ''' : ''}

    <div class="footer">
      ILAR Clinic Management System · Automatically generated notification
    </div>
  </div>
</body>
</html>
''';

    final subject =
        '🔔 New Booking (${appointment.bookingRef}): ${appointment.patientName} - $dateFormatted at $timeFormatted [PENDING]';
    return _sendBrevoEmail(
      subject: subject,
      htmlBody: htmlBody,
      recipientName: 'Dr. ${appointment.doctor.name} / ILAR Clinic Reception',
    );
  }

  /// Sends an email notification when an appointment is cancelled by patient or staff.
  static Future<bool> sendCancellationAlert({
    required Appointment appointment,
    required String reason,
    String cancelledBy = 'Patient',
  }) async {
    final dateFormatted = DateFormat('EEEE, d MMMM yyyy')
        .format(appointment.dateTime);
    final timeFormatted = DateFormat('h:mm a').format(appointment.dateTime);

    final htmlBody =
        '''
<!DOCTYPE html>
<html>
<head>
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif; background-color: #fef2f2; margin: 0; padding: 20px; }
    .card { background-color: #ffffff; border-radius: 12px; max-width: 560px; margin: 0 auto; padding: 28px; box-shadow: 0 4px 12px rgba(0,0,0,0.06); border: 1px solid #fee2e2; }
    .badge { display: inline-block; background-color: #FEE2E2; color: #DC2626; padding: 4px 10px; border-radius: 6px; font-size: 13px; font-weight: 700; text-transform: uppercase; margin-bottom: 16px; }
    h2 { color: #991B1B; margin: 0 0 16px; font-size: 20px; }
    .info-row { display: flex; justify-content: space-between; padding: 10px 0; border-bottom: 1px solid #f8fafc; font-size: 14px; }
    .label { color: #64748B; font-weight: 500; }
    .value { color: #0F172A; font-weight: 600; text-align: right; }
    .footer { margin-top: 24px; padding-top: 16px; border-top: 1px dashed #cbd5e1; font-size: 12px; color: #94A3B8; text-align: center; }
  </style>
</head>
<body>
  <div class="card">
    <div class="badge">🔴 Appointment Cancelled</div>
    <h2>Booking Cancellation Notice</h2>
    <p style="color: #475569; font-size: 14px; line-height: 1.5; margin-bottom: 20px;">
      An appointment has been cancelled. The time slot has been released back into clinic availability.
    </p>

    <div class="info-row">
      <span class="label">Booking Ref:</span>
      <span class="value">${appointment.bookingRef}</span>
    </div>
    <div class="info-row">
      <span class="label">Patient Name:</span>
      <span class="value">${appointment.patientName}</span>
    </div>
    <div class="info-row">
      <span class="label">Patient Phone:</span>
      <span class="value">${appointment.patientPhone}</span>
    </div>
    <div class="info-row">
      <span class="label">Doctor Assigned:</span>
      <span class="value">${appointment.doctor.name} (${appointment.doctor.specialty})</span>
    </div>
    <div class="info-row">
      <span class="label">Cancelled Slot:</span>
      <span class="value">$dateFormatted at $timeFormatted</span>
    </div>
    <div class="info-row">
      <span class="label">Cancelled By:</span>
      <span class="value">$cancelledBy</span>
    </div>
    <div class="info-row">
      <span class="label">Reason:</span>
      <span class="value" style="color: #DC2626;">$reason</span>
    </div>

    <div class="footer">
      ILAR Clinic Management System · Automatically generated cancellation notification
    </div>
  </div>
</body>
</html>
''';

    final subject =
        '🔴 Cancelled Booking (${appointment.bookingRef}): ${appointment.patientName} - $dateFormatted [CANCELLED]';
    return _sendBrevoEmail(
      subject: subject,
      htmlBody: htmlBody,
      recipientName: 'Dr. ${appointment.doctor.name} / ILAR Clinic',
    );
  }

  /// Sends an email notification when an appointment is rescheduled to a new slot.
  static Future<bool> sendRescheduleAlert({
    required Appointment appointment,
    required DateTime oldDateTime,
    required DateTime newDateTime,
  }) async {
    final oldFormatted = DateFormat('EEE, d MMM yyyy · h:mm a')
        .format(oldDateTime);
    final newFormatted = DateFormat('EEE, d MMM yyyy · h:mm a')
        .format(newDateTime);

    final htmlBody =
        '''
<!DOCTYPE html>
<html>
<head>
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif; background-color: #f0fdf4; margin: 0; padding: 20px; }
    .card { background-color: #ffffff; border-radius: 12px; max-width: 560px; margin: 0 auto; padding: 28px; box-shadow: 0 4px 12px rgba(0,0,0,0.06); border: 1px solid #bbf7d0; }
    .badge { display: inline-block; background-color: #DBEAFE; color: #1E40AF; padding: 4px 10px; border-radius: 6px; font-size: 13px; font-weight: 700; text-transform: uppercase; margin-bottom: 16px; }
    h2 { color: #1E3A8A; margin: 0 0 16px; font-size: 20px; }
    .info-row { display: flex; justify-content: space-between; padding: 10px 0; border-bottom: 1px solid #f1f5f9; font-size: 14px; }
    .label { color: #64748B; font-weight: 500; }
    .value { color: #0F172A; font-weight: 600; text-align: right; }
    .footer { margin-top: 24px; padding-top: 16px; border-top: 1px dashed #cbd5e1; font-size: 12px; color: #94A3B8; text-align: center; }
  </style>
</head>
<body>
  <div class="card">
    <div class="badge">📅 Appointment Rescheduled</div>
    <h2>Appointment Reschedule Notice</h2>
    <p style="color: #475569; font-size: 14px; line-height: 1.5; margin-bottom: 20px;">
      An appointment has been moved to a new date and time.
    </p>

    <div class="info-row">
      <span class="label">Booking Ref:</span>
      <span class="value">${appointment.bookingRef}</span>
    </div>
    <div class="info-row">
      <span class="label">Patient Name:</span>
      <span class="value">${appointment.patientName}</span>
    </div>
    <div class="info-row">
      <span class="label">Patient Phone:</span>
      <span class="value">${appointment.patientPhone}</span>
    </div>
    <div class="info-row">
      <span class="label">Doctor Assigned:</span>
      <span class="value">${appointment.doctor.name}</span>
    </div>
    <div class="info-row">
      <span class="label">Previous Slot:</span>
      <span class="value" style="text-decoration: line-through; color: #94A3B8;">$oldFormatted</span>
    </div>
    <div class="info-row">
      <span class="label">New Confirmed Slot:</span>
      <span class="value" style="color: #034DA2;">$newFormatted</span>
    </div>

    <div class="footer">
      ILAR Clinic Management System · Automatically generated reschedule notification
    </div>
  </div>
</body>
</html>
''';

    final subject =
        '📅 Rescheduled Booking (${appointment.bookingRef}): ${appointment.patientName} - Moved to $newFormatted';
    return _sendBrevoEmail(
      subject: subject,
      htmlBody: htmlBody,
      recipientName: 'Dr. ${appointment.doctor.name} / ILAR Clinic',
    );
  }

  /// Sends an email notification 1 day before an upcoming patient follow-up date.
  static Future<bool> sendFollowUpReminderEmail({
    required String patientName,
    required String patientPhone,
    required String doctorName,
    required DateTime followUpDate,
    String? diagnosis,
    String? notes,
  }) async {
    final followUpFormatted = DateFormat('EEEE, d MMMM yyyy')
        .format(followUpDate);

    final htmlBody =
        '''
<!DOCTYPE html>
<html>
<head>
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif; background-color: #f8fafc; margin: 0; padding: 20px; }
    .card { background-color: #ffffff; border-radius: 12px; max-width: 560px; margin: 0 auto; padding: 28px; box-shadow: 0 4px 12px rgba(0,0,0,0.06); border: 1px solid #e2e8f0; }
    .badge { display: inline-block; background-color: #E0E7FF; color: #3730A3; padding: 4px 10px; border-radius: 6px; font-size: 13px; font-weight: 700; text-transform: uppercase; margin-bottom: 16px; }
    h2 { color: #1E1B4B; margin: 0 0 16px; font-size: 20px; }
    .info-row { display: flex; justify-content: space-between; padding: 10px 0; border-bottom: 1px solid #f1f5f9; font-size: 14px; }
    .label { color: #64748B; font-weight: 500; }
    .value { color: #0F172A; font-weight: 600; text-align: right; }
    .footer { margin-top: 24px; padding-top: 16px; border-top: 1px dashed #cbd5e1; font-size: 12px; color: #94A3B8; text-align: center; }
  </style>
</head>
<body>
  <div class="card">
    <div class="badge">🩺 Patient Follow-Up Reminder (Tomorrow)</div>
    <h2>Follow-Up Consultation Scheduled</h2>
    <p style="color: #475569; font-size: 14px; line-height: 1.5; margin-bottom: 20px;">
      This is a 1-day advance reminder that patient <strong>$patientName</strong> has a scheduled clinical follow-up tomorrow.
    </p>

    <div class="info-row">
      <span class="label">Patient Name:</span>
      <span class="value">$patientName</span>
    </div>
    <div class="info-row">
      <span class="label">Patient Phone:</span>
      <span class="value">$patientPhone</span>
    </div>
    <div class="info-row">
      <span class="label">Attending Doctor:</span>
      <span class="value">$doctorName</span>
    </div>
    <div class="info-row">
      <span class="label">Follow-Up Date:</span>
      <span class="value" style="color: #4338CA;">Tomorrow ($followUpFormatted)</span>
    </div>
    ${diagnosis != null && diagnosis.isNotEmpty ? '''
    <div class="info-row">
      <span class="label">Primary Diagnosis:</span>
      <span class="value">$diagnosis</span>
    </div>
    ''' : ''}
    ${notes != null && notes.isNotEmpty ? '''
    <div class="info-row">
      <span class="label">Clinical Advice / Notes:</span>
      <span class="value">$notes</span>
    </div>
    ''' : ''}

    <div class="footer">
      ILAR Clinic Management System · Automatically generated follow-up alert
    </div>
  </div>
</body>
</html>
''';

    final subject =
        '🩺 Tomorrow\'s Patient Follow-Up: $patientName with $doctorName ($followUpFormatted)';
    return _sendBrevoEmail(
      subject: subject,
      htmlBody: htmlBody,
      recipientName: '$doctorName / ILAR Clinic Desk',
    );
  }

  /// Sends an email notification when a booking status changes (e.g., Confirmed).
  static Future<bool> sendBookingStatusAlert({
    required Appointment appointment,
    required String statusLabel,
    String? note,
  }) async {
    final dateFormatted =
        DateFormat('EEEE, d MMMM yyyy').format(appointment.dateTime);
    final timeFormatted = DateFormat('h:mm a').format(appointment.dateTime);

    final htmlBody = '''
<!DOCTYPE html>
<html>
<head>
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif; background-color: #f4f6f8; margin: 0; padding: 20px; }
    .card { background-color: #ffffff; border-radius: 12px; max-width: 560px; margin: 0 auto; padding: 28px; box-shadow: 0 4px 12px rgba(0,0,0,0.06); border: 1px solid #e2e8f0; }
    .badge { display: inline-block; background-color: #DCFCE7; color: #166534; padding: 4px 10px; border-radius: 6px; font-size: 13px; font-weight: 700; text-transform: uppercase; margin-bottom: 16px; }
    h2 { color: #0F172A; margin: 0 0 16px; font-size: 20px; }
    .info-row { display: flex; justify-content: space-between; padding: 10px 0; border-bottom: 1px solid #f1f5f9; font-size: 14px; }
    .label { color: #64748B; font-weight: 500; }
    .value { color: #0F172A; font-weight: 600; text-align: right; }
    .footer { margin-top: 24px; padding-top: 16px; border-top: 1px dashed #cbd5e1; font-size: 12px; color: #94A3B8; text-align: center; }
  </style>
</head>
<body>
  <div class="card">
    <div class="badge">📋 Booking $statusLabel</div>
    <h2>Appointment Status Updated</h2>
    <div class="info-row"><span class="label">Booking Ref:</span><span class="value">${appointment.bookingRef}</span></div>
    <div class="info-row"><span class="label">Patient:</span><span class="value">${appointment.patientName} (${appointment.patientPhone})</span></div>
    <div class="info-row"><span class="label">Doctor:</span><span class="value">${appointment.doctor.name}</span></div>
    <div class="info-row"><span class="label">Date & Time:</span><span class="value">$dateFormatted at $timeFormatted</span></div>
    <div class="info-row"><span class="label">Status:</span><span class="value">$statusLabel</span></div>
    ${note != null && note.isNotEmpty ? '<div class="info-row"><span class="label">Note:</span><span class="value">$note</span></div>' : ''}
    <div class="footer">ILAR Clinic Management System · Automated booking alert</div>
  </div>
</body>
</html>
''';

    return _sendBrevoEmail(
      subject:
          '📋 Booking $statusLabel (${appointment.bookingRef}): ${appointment.patientName} - $dateFormatted',
      htmlBody: htmlBody,
      recipientName: 'ILAR Clinic Desk',
    );
  }

  /// Sends an email notification when a doctor marks dates unavailable or reopens OPD.
  static Future<bool> sendDoctorUnavailableAlert({
    required String doctorName,
    required List<String> dates,
    required String reason,
    int affectedAppointmentsCount = 0,
    bool reopened = false,
  }) async {
    final datesLabel = dates.join(', ');
    final badgeText = reopened ? '✅ OPD Reopened' : '🚫 Doctor Unavailable';
    final badgeBg = reopened ? '#DCFCE7' : '#FEE2E2';
    final badgeFg = reopened ? '#166534' : '#DC2626';

    final htmlBody = '''
<!DOCTYPE html>
<html>
<head>
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif; background-color: #f8fafc; margin: 0; padding: 20px; }
    .card { background-color: #ffffff; border-radius: 12px; max-width: 560px; margin: 0 auto; padding: 28px; box-shadow: 0 4px 12px rgba(0,0,0,0.06); border: 1px solid #e2e8f0; }
    .badge { display: inline-block; background-color: $badgeBg; color: $badgeFg; padding: 4px 10px; border-radius: 6px; font-size: 13px; font-weight: 700; text-transform: uppercase; margin-bottom: 16px; }
    h2 { color: #0F172A; margin: 0 0 16px; font-size: 20px; }
    .info-row { display: flex; justify-content: space-between; padding: 10px 0; border-bottom: 1px solid #f1f5f9; font-size: 14px; }
    .label { color: #64748B; font-weight: 500; }
    .value { color: #0F172A; font-weight: 600; text-align: right; }
    .footer { margin-top: 24px; padding-top: 16px; border-top: 1px dashed #cbd5e1; font-size: 12px; color: #94A3B8; text-align: center; }
  </style>
</head>
<body>
  <div class="card">
    <div class="badge">$badgeText</div>
    <h2>${reopened ? 'OPD Schedule Reopened' : 'Doctor Leave / OPD Closure Alert'}</h2>
    <div class="info-row"><span class="label">Doctor:</span><span class="value">$doctorName</span></div>
    <div class="info-row"><span class="label">Date(s):</span><span class="value">$datesLabel</span></div>
    ${!reopened ? '<div class="info-row"><span class="label">Reason:</span><span class="value">$reason</span></div>' : ''}
    ${!reopened ? '<div class="info-row"><span class="label">Existing Bookings Affected:</span><span class="value">$affectedAppointmentsCount</span></div>' : ''}
    <div class="footer">ILAR Clinic Management System · Automated schedule alert</div>
  </div>
</body>
</html>
''';

    final subject = reopened
        ? '✅ OPD Reopened: $doctorName ($datesLabel)'
        : '🚫 Doctor Unavailable: $doctorName on $datesLabel ($reason)';
    return _sendBrevoEmail(
      subject: subject,
      htmlBody: htmlBody,
      recipientName: 'ILAR Clinic Desk',
    );
  }

  /// Sends an email notification for billing events (created, paid, review, rejected).
  static Future<bool> sendBillingAlert({
    required BillRx bill,
    required String eventTitle,
    String? extraNote,
  }) async {
    final itemsHtml = bill.items
        .map(
          (it) =>
              '<div class="info-row"><span class="label">${it.name}</span><span class="value">₹${it.amount.toStringAsFixed(0)}</span></div>',
        )
        .join('\n');

    final htmlBody = '''
<!DOCTYPE html>
<html>
<head>
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif; background-color: #f4f6f8; margin: 0; padding: 20px; }
    .card { background-color: #ffffff; border-radius: 12px; max-width: 560px; margin: 0 auto; padding: 28px; box-shadow: 0 4px 12px rgba(0,0,0,0.06); border: 1px solid #e2e8f0; }
    .badge { display: inline-block; background-color: #DBEAFE; color: #1E40AF; padding: 4px 10px; border-radius: 6px; font-size: 13px; font-weight: 700; text-transform: uppercase; margin-bottom: 16px; }
    h2 { color: #0F172A; margin: 0 0 16px; font-size: 20px; }
    .info-row { display: flex; justify-content: space-between; padding: 8px 0; border-bottom: 1px solid #f1f5f9; font-size: 14px; }
    .label { color: #64748B; font-weight: 500; }
    .value { color: #0F172A; font-weight: 600; text-align: right; }
    .footer { margin-top: 24px; padding-top: 16px; border-top: 1px dashed #cbd5e1; font-size: 12px; color: #94A3B8; text-align: center; }
  </style>
</head>
<body>
  <div class="card">
    <div class="badge">💳 $eventTitle</div>
    <h2>Bill ${bill.id} · ₹${bill.totalAmount.toStringAsFixed(0)}</h2>
    <div class="info-row"><span class="label">Patient:</span><span class="value">${bill.patientName} (${bill.patientPhone})</span></div>
    <div class="info-row"><span class="label">Doctor:</span><span class="value">${bill.doctorName}</span></div>
    <div class="info-row"><span class="label">Status:</span><span class="value">${bill.paymentStatus.name.toUpperCase()}${bill.paymentMethod != null ? ' (${bill.paymentMethod!.name.toUpperCase()})' : ''}</span></div>
    $itemsHtml
    <div class="info-row"><span class="label"><strong>Total</strong></span><span class="value"><strong>₹${bill.totalAmount.toStringAsFixed(0)}</strong></span></div>
    ${extraNote != null && extraNote.isNotEmpty ? '<div class="info-row"><span class="label">Note:</span><span class="value">$extraNote</span></div>' : ''}
    <div class="footer">ILAR Clinic Management System · Automated billing notification</div>
  </div>
</body>
</html>
''';

    return _sendBrevoEmail(
      subject:
          '💳 $eventTitle (${bill.id}): ${bill.patientName} · ₹${bill.totalAmount.toStringAsFixed(0)}',
      htmlBody: htmlBody,
      recipientName: 'ILAR Clinic Accounts',
    );
  }

  /// Sends an email notification when a pharmacy medicine hits low stock or out of stock.
  static Future<bool> sendPharmacyStockAlert({
    required String medicineName,
    required String genericName,
    required String strength,
    required String form,
    required int currentStock,
    required int lowStockThreshold,
  }) async {
    final isOutOfStock = currentStock <= 0;
    final badgeText = isOutOfStock ? '🚨 OUT OF STOCK' : '⚠️ LOW STOCK';
    final badgeBg = isOutOfStock ? '#FEE2E2' : '#FEF3C7';
    final badgeFg = isOutOfStock ? '#DC2626' : '#B45309';

    final htmlBody = '''
<!DOCTYPE html>
<html>
<head>
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif; background-color: #fef2f2; margin: 0; padding: 20px; }
    .card { background-color: #ffffff; border-radius: 12px; max-width: 560px; margin: 0 auto; padding: 28px; box-shadow: 0 4px 12px rgba(0,0,0,0.06); border: 1px solid #fecaca; }
    .badge { display: inline-block; background-color: $badgeBg; color: $badgeFg; padding: 4px 10px; border-radius: 6px; font-size: 13px; font-weight: 700; text-transform: uppercase; margin-bottom: 16px; }
    h2 { color: #0F172A; margin: 0 0 16px; font-size: 20px; }
    .info-row { display: flex; justify-content: space-between; padding: 10px 0; border-bottom: 1px solid #f1f5f9; font-size: 14px; }
    .label { color: #64748B; font-weight: 500; }
    .value { color: #0F172A; font-weight: 600; text-align: right; }
    .footer { margin-top: 24px; padding-top: 16px; border-top: 1px dashed #cbd5e1; font-size: 12px; color: #94A3B8; text-align: center; }
  </style>
</head>
<body>
  <div class="card">
    <div class="badge">$badgeText</div>
    <h2>Pharmacy Inventory Alert</h2>
    <div class="info-row"><span class="label">Medicine:</span><span class="value">$medicineName ($strength $form)</span></div>
    <div class="info-row"><span class="label">Generic:</span><span class="value">$genericName</span></div>
    <div class="info-row"><span class="label">Current Stock:</span><span class="value" style="color: $badgeFg;">$currentStock units</span></div>
    <div class="info-row"><span class="label">Reorder Threshold:</span><span class="value">$lowStockThreshold units</span></div>
    <div class="footer">ILAR Clinic Pharmacy · Automated inventory alert</div>
  </div>
</body>
</html>
''';

    return _sendBrevoEmail(
      subject:
          '${isOutOfStock ? '🚨 OUT OF STOCK' : '⚠️ LOW STOCK'}: $medicineName ($strength) - $currentStock left',
      htmlBody: htmlBody,
      recipientName: 'ILAR Clinic Pharmacy',
    );
  }

  /// Internal helper to deliver email via direct Brevo API (when `BREVO_API_KEY` is provided)
  /// or via the Cloudflare Worker `/email/send` proxy.
  static Future<bool> _sendBrevoEmail({
    required String subject,
    required String htmlBody,
    required String recipientName,
  }) async {
    if (_testInterceptor != null) {
      return _testInterceptor!(
        subject: subject,
        htmlBody: htmlBody,
        recipientName: recipientName,
      );
    }

    final client = _testClient ?? http.Client();
    final shouldCloseClient = _testClient == null;

    try {
      final useDirectBrevo = _apiKey.trim().isNotEmpty;
      final uri = Uri.parse(
        useDirectBrevo ? 'https://api.brevo.com/v3/smtp/email' : _proxyUrl,
      );
      final payload = useDirectBrevo
          ? {
              'sender': {'name': _senderName, 'email': _senderEmail},
              'to': [
                {'email': _adminEmail, 'name': recipientName},
              ],
              'subject': subject,
              'htmlContent': htmlBody,
            }
          : {
              'toEmail': _adminEmail,
              'recipientName': recipientName,
              'subject': subject,
              'htmlContent': htmlBody,
            };

      final headers = <String, String>{
        'content-type': 'application/json; charset=utf-8',
        'accept': 'application/json',
        if (useDirectBrevo) 'api-key': _apiKey,
      };

      final response = await client.post(
        uri,
        headers: headers,
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        debugPrint('Brevo email sent successfully: $subject');
        return true;
      } else {
        debugPrint(
          'Brevo email error (${response.statusCode}): ${response.body}',
        );
        return false;
      }
    } catch (e) {
      debugPrint('Failed to send Brevo email: $e');
      return false;
    } finally {
      if (shouldCloseClient) {
        client.close();
      }
    }
  }
}
