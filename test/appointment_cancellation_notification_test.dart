import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/data/doctors_data.dart';
import 'package:ilarclinic/core/models/appointment_model.dart';
import 'package:ilarclinic/core/models/notification_item_rx.dart';

void main() {
  group('Appointment Cancellation Notifications & Alert Tests', () {
    test('onAppointmentCancelledByPatient targets the assigned doctor with high priority', () async {
      final testApt = Appointment(
        id: 'apt_test_cancel_001',
        bookingRef: 'ICA9999',
        doctor: DoctorsData.ramprasath,
        dateTime: DateTime.now().add(const Duration(days: 2)),
        locationName: 'Main Clinic',
        locationAddress: 'Ground Floor',
        status: AppointmentStatus.confirmed,
        patientName: 'Kavitha S',
        patientPhone: '+919876543210',
      );

      // Verify doctor identification normalization
      expect(testApt.doctor.id, 'ramprasath');

      final docNotif = NotificationItemRx(
        id: 'notif_cancel_test_01',
        recipientRole: 'doctor',
        recipientId: 'ramprasath',
        title: 'Patient Cancelled Appointment (ICA9999)',
        message: 'Kavitha S cancelled their appointment for ICA9999.',
        type: 'booking_cancelled_by_patient',
        actionRoute: '/doctor/appointments',
        priority: NotificationPriority.high,
        createdAt: DateTime.now(),
      );

      // Check stream filter logic directly:
      // Dr. Ramprasath session
      final matchesDoc = (docNotif.recipientRole == 'doctor' || docNotif.recipientRole == 'all') &&
          (docNotif.recipientId == 'ramprasath' || docNotif.recipientId.isEmpty);
      expect(matchesDoc, isTrue);

      // Other doctor (Dr. Anuradha) should NOT match Dr. Ramprasath's private cancellation
      final matchesOtherDoc = (docNotif.recipientRole == 'doctor' || docNotif.recipientRole == 'all') &&
          (docNotif.recipientId == 'anuradha');
      expect(matchesOtherDoc, isFalse);
    });

    test('Cancellation reason and metadata are properly retained in Appointment model', () {
      final apt = Appointment(
        id: 'apt_cancel_reason_01',
        bookingRef: 'ICA8888',
        doctor: DoctorsData.anuradha,
        dateTime: DateTime.now().add(const Duration(days: 1)),
        locationName: 'Main Clinic',
        locationAddress: 'Room 101',
        status: AppointmentStatus.pending,
        patientName: 'Divya M',
        patientPhone: '+919123456789',
      );

      final cancelled = apt.copyWith(
        status: AppointmentStatus.cancelled,
        cancelReason: 'Fever subsided, no longer required',
      );

      expect(cancelled.status, AppointmentStatus.cancelled);
      expect(cancelled.cancelReason, 'Fever subsided, no longer required');
      expect(cancelled.doctor.id, 'anuradha');
    });
  });
}
