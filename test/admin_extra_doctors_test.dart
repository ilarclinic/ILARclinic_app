import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/data/doctors_data.dart';
import 'package:ilarclinic/core/models/doctor_model.dart';
import 'package:ilarclinic/core/providers/appointments_provider.dart';
import 'package:ilarclinic/core/providers/doctors_schedule_provider.dart';
import 'package:ilarclinic/core/providers/session_provider.dart';
import 'package:ilarclinic/features/home/ui/doctor_detail_screen.dart';
import 'package:ilarclinic/features/home/ui/home_screen.dart';

void main() {
  test('Doctor.fromJson / toJson preserves roleTag, degrees, bio, and initials',
      () {
    final doc = Doctor.fromJson({
      'id': 'doc_jr_1',
      'name': 'Dr. Karthik Sundar',
      'roleTag': 'Junior Doctor',
      'specialty': 'Orthopaedics',
      'credentials': 'MBBS, MS Ortho',
      'shortBio': 'Assisting in trauma & joint care.',
      'isActive': true,
    });

    expect(doc.id, 'doc_jr_1');
    expect(doc.roleTag, 'Junior Doctor');
    expect(doc.credentials, 'MBBS, MS Ortho');
    expect(doc.initials, 'KS');

    final roundTrip = Doctor.fromJson(doc.toJson());
    expect(roundTrip.roleTag, 'Junior Doctor');
    expect(roundTrip.shortBio, 'Assisting in trauma & joint care.');
  });

  test('mergeLiveDoctors merges core specialists with active extra doctors', () {
    final jr = Doctor.fromJson({
      'id': 'doc_jr_1',
      'name': 'Dr. Karthik',
      'roleTag': 'Junior Doctor',
      'specialty': 'Orthopaedics',
      'credentials': 'MBBS',
      'isActive': true,
    });
    final hidden = Doctor.fromJson({
      'id': 'doc_jr_2',
      'name': 'Dr. Hidden',
      'roleTag': 'Junior Doctor',
      'specialty': 'Orthopaedics',
      'credentials': 'MBBS',
      'isActive': false,
    });

    final merged = mergeLiveDoctors(
      baseDoctors: DoctorsData.all,
      extraDoctors: [jr, hidden],
      allClinics: const [],
    );

    expect(merged.map((d) => d.id), contains('doc_jr_1'));
    expect(merged.map((d) => d.id), isNot(contains('doc_jr_2')));
    expect(merged.length, DoctorsData.all.length + 1);
  });

  testWidgets('Patient HomeScreen displays extra doctor roleTag',
      (tester) async {
    final extra = Doctor.fromJson({
      'id': 'doc_jr_1',
      'name': 'Dr. Karthik Sundar',
      'roleTag': 'Junior Doctor',
      'specialty': 'Orthopaedics',
      'credentials': 'MBBS, MS Ortho',
      'shortBio': 'Assisting in trauma care.',
      'isActive': true,
    });

    final merged = mergeLiveDoctors(
      baseDoctors: DoctorsData.all,
      extraDoctors: [extra],
      allClinics: const [],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialSessionProvider.overrideWithValue(
            const SessionState(
              role: UserRole.patient,
              phone: '+919898989898',
            ),
          ),
          appointmentsProvider.overrideWith((_) => AppointmentsNotifier()),
          liveDoctorsProvider.overrideWithValue(merged),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dr. Karthik Sundar'), findsOneWidget);
    expect(find.text('Junior Doctor'), findsOneWidget);
  });

  testWidgets('Patient DoctorDetailScreen displays extra doctor roleTag',
      (tester) async {
    final extra = Doctor.fromJson({
      'id': 'doc_jr_1',
      'name': 'Dr. Karthik Sundar',
      'roleTag': 'Junior Doctor',
      'specialty': 'Orthopaedics',
      'credentials': 'MBBS, MS Ortho',
      'shortBio': 'Assisting in trauma care.',
      'isActive': true,
    });

    final merged = mergeLiveDoctors(
      baseDoctors: DoctorsData.all,
      extraDoctors: [extra],
      allClinics: const [],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          liveDoctorsProvider.overrideWithValue(merged),
        ],
        child: const MaterialApp(
          home: DoctorDetailScreen(doctorId: 'doc_jr_1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dr. Karthik Sundar'), findsOneWidget);
    expect(find.text('Junior Doctor'), findsOneWidget);
    expect(find.text('MBBS, MS Ortho'), findsOneWidget);
  });
}
