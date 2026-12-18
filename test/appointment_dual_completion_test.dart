import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/data/doctors_data.dart';
import 'package:ilarclinic/core/models/appointment_model.dart';

Appointment _makeApt({
  required AppointmentStatus status,
  required DateTime dateTime,
}) {
  return Appointment(
    id: 'apt_dual_1',
    bookingRef: 'ILAR-777',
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
  test('future confirmed appointment marked completed moves to past immediately',
      () {
    final now = DateTime(2026, 12, 15, 10, 0);
    final futureApt = _makeApt(
      status: AppointmentStatus.completed,
      dateTime: now.add(const Duration(days: 1)),
    );

    expect(futureApt.isEffectivelyPast(now: now), isTrue);
    expect(futureApt.isEffectivelyUpcoming(now: now), isFalse);
  });

  test('confirmed appointment > 2 hours past dateTime moves to past automatically',
      () {
    final now = DateTime(2026, 12, 15, 14, 0);
    final oldApt = _makeApt(
      status: AppointmentStatus.confirmed,
      dateTime: now.subtract(const Duration(hours: 3)),
    );

    expect(oldApt.isEffectivelyPast(now: now), isTrue);
    expect(oldApt.isEffectivelyUpcoming(now: now), isFalse);
  });

  test('confirmed appointment within 2-hour window stays upcoming until completed',
      () {
    final now = DateTime(2026, 12, 15, 14, 0);
    final recentApt = _makeApt(
      status: AppointmentStatus.confirmed,
      dateTime: now.subtract(const Duration(hours: 1)),
    );

    expect(recentApt.isEffectivelyPast(now: now), isFalse);
    expect(recentApt.isEffectivelyUpcoming(now: now), isTrue);
  });

  test('cancelled and noShow appointments are always past', () {
    final now = DateTime(2026, 12, 15, 10, 0);
    final futureTime = now.add(const Duration(hours: 5));

    for (final status in [
      AppointmentStatus.cancelled,
      AppointmentStatus.noShow,
    ]) {
      final apt = _makeApt(status: status, dateTime: futureTime);
      expect(apt.isEffectivelyPast(now: now), isTrue);
      expect(apt.isEffectivelyUpcoming(now: now), isFalse);
    }
  });
}
