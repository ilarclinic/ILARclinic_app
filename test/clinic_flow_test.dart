import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/data/doctors_data.dart';
import 'package:ilarclinic/core/models/appointment_model.dart';
import 'package:ilarclinic/core/models/record_model.dart';
import 'package:ilarclinic/core/providers/appointments_provider.dart';
import 'package:ilarclinic/core/providers/notifications_provider.dart';
import 'package:ilarclinic/core/providers/records_provider.dart';
import 'package:ilarclinic/core/providers/user_provider.dart';

void main() {
  group('Doctor & Clinic Data Tests', () {
    test('Both specialists are configured with accurate clinic details', () {
      expect(DoctorsData.all.length, 2);

      final ram = DoctorsData.ramprasath;
      expect(ram.id, 'ramprasath');
      expect(ram.initials, 'DR');
      expect(ram.schedule.length, 1);
      expect(ram.schedule.first.weekdays.contains(1), isTrue); // Mon
      expect(ram.schedule.first.weekdays.contains(6), isTrue); // Sat

      final anu = DoctorsData.anuradha;
      expect(anu.id, 'anuradha');
      expect(anu.initials, 'LA');
      expect(anu.schedule.length, 3);

      // Check the temporarily unavailable clinic
      final unavailable = anu.schedule.firstWhere((s) => s.temporarilyUnavailable);
      expect(unavailable.locationName, contains('Barracks Road'));
    });
  });

  group('User Profile Provider Tests', () {
    test('Calculates age and initials accurately', () {
      final user = UserProfile(
        fullName: 'Adil Khan',
        phone: '+91 9876543210',
        dob: DateTime(2000, 1, 1),
        gender: 'Male',
      );

      expect(user.initials, 'AK');
      expect(user.age, greaterThanOrEqualTo(24));

      final singleNameUser = user.copyWith(fullName: 'Ramesh');
      expect(singleNameUser.initials, 'R');
    });

    test('UserNotifier updates from authentication', () {
      final notifier = UserNotifier();
      notifier.updateFromAuth(
        fullName: 'Priya Sundaram',
        dob: DateTime(1995, 6, 15),
        gender: 'Female',
        email: 'priya@gmail.com',
      );

      expect(notifier.state.fullName, 'Priya Sundaram');
      expect(notifier.state.initials, 'PS');
      expect(notifier.state.email, 'priya@gmail.com');
    });
  });

  group('Appointments Provider Tests', () {
    test('Sequential booking reference numbers generate correctly (ICA1001, ICA1002)', () {
      final notifier = AppointmentsNotifier();
      final ref1 = notifier.generateNextBookingRef();
      expect(ref1, 'ICA1001');

      final ref2 = notifier.generateNextBookingRef();
      expect(ref2, 'ICA1002');

      final ref3 = notifier.generateNextBookingRef();
      expect(ref3, 'ICA1003');
    });

    test('Adding and querying active appointments works correctly', () {
      final notifier = AppointmentsNotifier();
      final upcomingDate = DateTime.now().add(const Duration(days: 3));
      final bookingRef = notifier.generateNextBookingRef();

      final newApt = Appointment(
        id: 'apt_test_001',
        bookingRef: bookingRef,
        doctor: DoctorsData.ramprasath,
        dateTime: upcomingDate,
        locationName: 'ILAR Clinic – Perambur (BB Road)',
        locationAddress: 'BB Road, Perambur',
        status: AppointmentStatus.confirmed,
        patientName: 'Adil',
      );

      notifier.addAppointment(newApt);

      expect(notifier.currentAppointments.length, 1);
      expect(notifier.activeAppointment?.bookingRef, 'ICA1001');

      // Test cancellation
      notifier.cancelAppointment('apt_test_001', reason: 'Patient rescheduled');
      expect(notifier.currentAppointments.isEmpty, isTrue);
      expect(notifier.pastAppointments.any((a) => a.id == 'apt_test_001'), isTrue);
    });
  });

  group('Reports & Notifications Tests', () {
    test('ReportsNotifier simulates upload and complete', () {
      final notifier = ReportsNotifier();
      final report = MedicalReport(
        id: 'rep_1',
        name: 'Blood Test',
        extension: 'pdf',
        uploadedAt: DateTime.now(),
        fileSizeBytes: 2048,
        localPath: '/dummy/path',
        status: UploadStatus.uploading,
      );

      notifier.addReport(report);
      expect(notifier.state.first.status, UploadStatus.uploading);

      notifier.completeUpload('rep_1');
      expect(notifier.state.first.status, UploadStatus.success);

      notifier.renameReport('rep_1', 'Lipid Profile');
      expect(notifier.state.first.name, 'Lipid Profile');
    });

    test('NotificationsNotifier tracks unread count and mark as read', () {
      final notifier = NotificationsNotifier();
      expect(notifier.unreadCount, 1);

      notifier.markAllAsRead();
      expect(notifier.unreadCount, 0);
    });

    test('PrescriptionsNotifier starts clean with zero mock prescriptions and accepts real prescriptions', () {
      final notifier = PrescriptionsNotifier();
      expect(notifier.state.isEmpty, isTrue);

      final realRx = Prescription(
        id: 'RX-REAL-001',
        doctorName: 'Dr. L. V. Anuradha',
        specialty: 'Obstetrician & Gynecologist',
        issuedAt: DateTime.now(),
        diagnosis: 'Antenatal Checkup',
        medicineCount: 2,
        pdfPath: '',
        patientName: 'Kavitha S.',
        patientAge: 29,
        patientGender: 'Female',
      );
      notifier.addPrescription(realRx);
      expect(notifier.state.length, 1);
      expect(notifier.state.first.patientName, 'Kavitha S.');
    });
  });
}
