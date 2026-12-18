import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/data/doctors_data.dart';
import 'package:ilarclinic/core/models/appointment_model.dart';
import 'package:ilarclinic/core/services/appointment_reminder_service.dart';

Appointment _makeApt({
  required AppointmentStatus status,
  required DateTime dateTime,
}) {
  return Appointment(
    id: 'apt_rem_1',
    bookingRef: 'ILAR-999',
    doctor: DoctorsData.ramprasath,
    dateTime: dateTime,
    locationName: 'ILAR Clinic - Anna Nagar',
    locationAddress: 'Chennai',
    status: status,
    patientName: 'Adil',
    patientPhone: '+919898989898',
  );
}

void main() {
  test('schedules all 5 reminders (24h, 12h, 6h, 1h, 30m) for confirmed booking',
      () {
    final now = DateTime(2026, 12, 14, 10, 0);
    final aptTime = now.add(const Duration(hours: 30));
    final apt = _makeApt(status: AppointmentStatus.confirmed, dateTime: aptTime);

    final specs = AppointmentReminderService.buildReminderSpecs(
      appointment: apt,
      remindersEnabled: true,
      now: now,
    );

    expect(specs.length, 5);
    expect(
      specs.map((s) => s.leadTime).toList(),
      const [
        Duration(hours: 24),
        Duration(hours: 12),
        Duration(hours: 6),
        Duration(hours: 1),
        Duration(minutes: 30),
      ],
    );
  });

  test('does not schedule reminders for pending or cancelled bookings', () {
    final now = DateTime(2026, 12, 14, 10, 0);
    final aptTime = now.add(const Duration(hours: 30));

    expect(
      AppointmentReminderService.buildReminderSpecs(
        appointment:
            _makeApt(status: AppointmentStatus.pending, dateTime: aptTime),
        remindersEnabled: true,
        now: now,
      ),
      isEmpty,
    );

    expect(
      AppointmentReminderService.buildReminderSpecs(
        appointment:
            _makeApt(status: AppointmentStatus.cancelled, dateTime: aptTime),
        remindersEnabled: true,
        now: now,
      ),
      isEmpty,
    );
  });

  test('skips past stages when confirmed less than 24h before visit', () {
    final now = DateTime(2026, 12, 14, 10, 0);
    final aptTime = now.add(const Duration(hours: 4));
    final apt = _makeApt(status: AppointmentStatus.confirmed, dateTime: aptTime);

    final specs = AppointmentReminderService.buildReminderSpecs(
      appointment: apt,
      remindersEnabled: true,
      now: now,
    );

    expect(
      specs.map((s) => s.leadTime).toList(),
      const [
        Duration(hours: 1),
        Duration(minutes: 30),
      ],
    );
  });
}
