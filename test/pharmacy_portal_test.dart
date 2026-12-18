import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ilarclinic/core/providers/session_provider.dart';
import 'package:ilarclinic/core/routing/app_router.dart';
import 'package:ilarclinic/doctor/data/models/medicine_rx.dart';
import 'package:ilarclinic/doctor/data/repositories/medicines_repository.dart';
import 'package:ilarclinic/doctor/providers/doctor_providers.dart';
import 'package:ilarclinic/doctor/ui/pharmacy/add_drug_screen.dart';
import 'package:ilarclinic/doctor/ui/pharmacy/pharmacy_screen.dart';
import 'package:ilarclinic/features/backend/auth_service.dart';
import 'package:ilarclinic/pharmacy/ui/pharmacy_alerts_screen.dart';
import 'package:ilarclinic/pharmacy/ui/pharmacy_profile_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('Pharmacist phone 7777777777 & OTP 777777 authenticate as UserRole.pharmacist',
      () async {
    SharedPreferences.setMockInitialValues({});
    expect(SessionNotifier.isPharmacistPhone('7777777777'), isTrue);
    expect(SessionNotifier.isPharmacistPhone('+91 77777 77777'), isTrue);
    expect(SessionNotifier.isStaffOrAdminPhone('7777777777'), isTrue);

    final auth = AuthService();
    final sendRes = await auth.requestOtpWithResult(rawPhone: '7777777777');
    expect(sendRes.success, isTrue);
    expect(sendRes.verificationId, 'staff_pin_flow');

    final wrongRes = await auth.verifyOtpWithResult(
      otp: '111111',
      rawPhone: '7777777777',
    );
    expect(wrongRes.success, isFalse);

    final okRes = await auth.verifyOtpWithResult(
      otp: '777777',
      rawPhone: '7777777777',
    );
    expect(okRes.success, isTrue);

    final notifier = SessionNotifier(const SessionState());
    notifier.signIn(rawPhone: '7777777777');
    expect(notifier.state.role, UserRole.pharmacist);
    expect(notifier.state.isPharmacist, isTrue);
    expect(homeRouteForSession(notifier.state), '/pharmacy/inventory');
  });

  for (final viewport in [
    (name: 'Mobile 360x780', size: const Size(360, 780)),
    (name: 'Desktop 1280x800', size: const Size(1280, 800)),
  ]) {
    testWidgets(
      'All Pharmacist screens render with zero overflow on ${viewport.name}',
      (tester) async {
        tester.view.physicalSize = viewport.size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final repo = LocalMedicinesRepository();
        const sampleMed = MedicineRx(
          id: 'med_1',
          brandName: 'Paracetamol 650',
          genericName: 'Acetaminophen',
          form: 'Tablet',
          strength: '650mg',
          specialty: 'general',
          quantityInStock: 5,
          lowStockThreshold: 20,
        );

        for (final screen in const <Widget>[
          PharmacyScreen(
            addDrugRoute: '/pharmacy/add',
            isPharmacistPortal: true,
          ),
          AddDrugScreen(
            defaultSpecialty: 'general',
            returnRoute: '/pharmacy/inventory',
          ),
          PharmacyAlertsScreen(),
          PharmacyProfileScreen(),
        ]) {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                medicinesRepositoryProvider.overrideWithValue(repo),
                medicinesStreamProvider
                    .overrideWith((ref) => Stream.value([sampleMed])),
              ],
              child: MaterialApp(home: screen),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow on ${screen.runtimeType} at ${viewport.name}',
          );
        }
      },
    );
  }
}
