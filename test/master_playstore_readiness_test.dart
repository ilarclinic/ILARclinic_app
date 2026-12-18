import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/models/clinic_info_config.dart';
import 'package:ilarclinic/core/providers/appointments_provider.dart';
import 'package:ilarclinic/core/providers/clinic_live_config_provider.dart';
import 'package:ilarclinic/core/providers/language_provider.dart';
import 'package:ilarclinic/core/providers/records_provider.dart';
import 'package:ilarclinic/core/providers/session_provider.dart';
import 'package:ilarclinic/doctor/data/models/doctor_clinic_rx.dart';
import 'package:ilarclinic/doctor/data/models/doctor_unavailability_rx.dart';
import 'package:ilarclinic/doctor/providers/doctor_providers.dart';
import 'package:ilarclinic/doctor/ui/billing/doctor_billing_screen.dart';
import 'package:ilarclinic/doctor/ui/profile/doctor_profile_screen.dart';
import 'package:ilarclinic/features/admin/ui/admin_panel_screen.dart';
import 'package:ilarclinic/features/appointments/ui/book_appointment_screen.dart';
import 'package:ilarclinic/features/home/ui/home_screen.dart';
import 'package:ilarclinic/features/profile/ui/about_clinic_screen.dart';
import 'package:ilarclinic/features/profile/ui/delete_account_screen.dart';
import 'package:ilarclinic/features/profile/ui/edit_profile_screen.dart';
import 'package:ilarclinic/features/profile/ui/help_support_screen.dart';
import 'package:ilarclinic/features/profile/ui/legal_documents_screen.dart';
import 'package:ilarclinic/features/profile/ui/profile_screen.dart';
import 'package:ilarclinic/features/records/ui/records_screen.dart';
import 'package:ilarclinic/receptionist/data/models/bill_rx.dart';
import 'package:ilarclinic/receptionist/data/models/patient_rx.dart';
import 'package:ilarclinic/receptionist/providers/receptionist_providers.dart';

/// Pumps [child] at [size] with optional [textScale] and fails if any
/// RenderFlex overflow or layout exception is thrown.
Future<void> pumpAndAssertNoOverflow(
  WidgetTester tester, {
  required Widget child,
  Size size = const Size(320, 568),
  double textScale = 1.2,
  List<Override> overrides = const [],
}) async {
  final layoutErrors = <FlutterErrorDetails>[];
  final prevOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    final msg = details.exceptionAsString();
    if (msg.contains('overflowed') ||
        msg.contains('RenderFlex') ||
        msg.contains('was given an infinite') ||
        msg.contains('hasSize')) {
      layoutErrors.add(details);
    }
    prevOnError?.call(details);
  };

  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;

  try {
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          builder: (context, w) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: w!,
          ),
          home: child,
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
  } finally {
    FlutterError.onError = prevOnError;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  }

  expect(
    layoutErrors.map((e) => e.exceptionAsString()).toList(),
    isEmpty,
    reason: 'UI overflow detected at $size (scale $textScale)',
  );
}

List<Override> _baseOverrides({String langCode = 'en'}) => [
      languageProvider.overrideWith(
        (ref) => LanguageNotifier()..setLanguageByCode(langCode),
      ),
      clinicInfoStreamProvider.overrideWith(
        (ref) => Stream.value(const ClinicInfoConfig()),
      ),
      legalDocumentsStreamProvider.overrideWith(
        (ref) => Stream.value(const LegalDocumentsConfig()),
      ),
      billsStreamProvider.overrideWith((ref) => Stream.value(const <BillRx>[])),
      patientsStreamProvider
          .overrideWith((ref) => Stream.value(const <PatientRx>[])),
      doctorUnavailabilityStreamProvider
          .overrideWith((ref) => Stream.value(const <DoctorUnavailabilityRx>[])),
      doctorUnavailabilityByDocIdProvider.overrideWith(
        (ref, id) => Stream.value(const <DoctorUnavailabilityRx>[]),
      ),
      currentDoctorClinicsStreamProvider
          .overrideWith((ref) => Stream.value(const <DoctorClinicRx>[])),
      doctorClinicsByIdStreamProvider
          .overrideWith((ref, id) => Stream.value(const <DoctorClinicRx>[])),
    ];

void main() {
  group('Play Store UI Overflow Stress Tests (320x568 @ 1.2x & 1280x800)', () {
    testWidgets('Patient HomeScreen renders overflow-free across all 6 languages',
        (tester) async {
      for (final lang in supportedLanguages) {
        await pumpAndAssertNoOverflow(
          tester,
          child: const HomeScreen(),
          size: const Size(320, 568),
          textScale: 1.2,
          overrides: _baseOverrides(langCode: lang.code),
        );
      }
    });

    testWidgets('Patient Profile, Edit, Help, About, Legal & Delete screens have zero overflow',
        (tester) async {
      final screens = <Widget>[
        const ProfileScreen(),
        const EditProfileScreen(),
        const HelpSupportScreen(),
        const AboutClinicScreen(),
        const LegalDocumentsScreen(initialTab: 0),
        const LegalDocumentsScreen(initialTab: 1),
        const LegalDocumentsScreen(initialTab: 2),
        const DeleteAccountScreen(),
        const RecordsScreen(initialTabIndex: 0),
        const RecordsScreen(initialTabIndex: 1),
        const BookAppointmentScreen(),
      ];

      for (final screen in screens) {
        await pumpAndAssertNoOverflow(
          tester,
          child: screen,
          size: const Size(320, 568),
          textScale: 1.15,
          overrides: _baseOverrides(),
        );
      }
    });

    testWidgets('Doctor Billing & Profile screens render overflow-free on mobile and desktop',
        (tester) async {
      for (final size in const [Size(320, 568), Size(375, 812), Size(1280, 800)]) {
        await pumpAndAssertNoOverflow(
          tester,
          child: const DoctorBillingScreen(),
          size: size,
          textScale: 1.1,
          overrides: _baseOverrides(),
        );
        await pumpAndAssertNoOverflow(
          tester,
          child: const DoctorProfileScreen(),
          size: size,
          textScale: 1.1,
          overrides: _baseOverrides(),
        );
      }
    });

    testWidgets('Admin Super Console renders overflow-free on narrow mobile',
        (tester) async {
      await pumpAndAssertNoOverflow(
        tester,
        child: const AdminPanelScreen(),
        size: const Size(320, 568),
        textScale: 1.1,
        overrides: _baseOverrides(),
      );
    });
  });

  group('Play Store Logical & Session Guard Checks', () {
    test('SessionNotifier & AppointmentsNotifier initialize cleanly without Firebase', () {
      final container = ProviderContainer(overrides: _baseOverrides());
      addTearDown(container.dispose);

      final session = container.read(sessionProvider);
      expect(session.isAuthenticated, isFalse);

      final apts = container.read(appointmentsProvider);
      expect(apts, isA<List>());

      final rx = container.read(prescriptionsProvider);
      expect(rx, isA<List>());
    });
  });
}
