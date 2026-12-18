import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ilarclinic/core/providers/appointments_provider.dart';
import 'package:ilarclinic/core/providers/records_provider.dart';
import 'package:ilarclinic/core/providers/session_provider.dart';
import 'package:ilarclinic/core/providers/theme_provider.dart';
import 'package:ilarclinic/core/providers/user_provider.dart';
import 'package:ilarclinic/core/theme/app_colors.dart';
import 'package:ilarclinic/core/theme/app_theme.dart';
import 'package:ilarclinic/features/appointments/ui/appointments_screen.dart';
import 'package:ilarclinic/features/home/ui/home_screen.dart';
import 'package:ilarclinic/features/profile/ui/profile_screen.dart';
import 'package:ilarclinic/features/records/ui/records_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('ThemeModeNotifier toggles and persists Dark Mode in SharedPreferences',
      () async {
    SharedPreferences.setMockInitialValues({});
    final notifier = ThemeModeNotifier(ThemeMode.light);
    expect(notifier.state, ThemeMode.light);

    await notifier.toggleDarkMode(true);
    expect(notifier.state, ThemeMode.dark);
    expect(await ThemeModeNotifier.loadSavedThemeMode(), ThemeMode.dark);

    await notifier.toggleDarkMode(false);
    expect(notifier.state, ThemeMode.light);
    expect(await ThemeModeNotifier.loadSavedThemeMode(), ThemeMode.light);
  });

  test('AppColorsDark uses clinical deep slate rather than pure black', () {
    expect(AppColorsDark.background, isNot(Colors.black));
    expect(AppColorsDark.background, const Color(0xFF0B1220));
    expect(AppColorsDark.card, const Color(0xFF131C2E));
    expect(AppColorsDark.textPrimary, const Color(0xFFE2E8F0));
  });

  testWidgets(
      'Patient ProfileScreen Dark Mode toggle updates themeModeProvider without overflow',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialSessionProvider.overrideWithValue(
            const SessionState(
              phone: '+919898989898',
              role: UserRole.patient,
              name: 'Adil',
            ),
          ),
          initialUserProfileProvider.overrideWithValue(
            UserProfile(
              fullName: 'Adil',
              phone: '+919898989898',
              dob: DateTime(1995, 1, 1),
              gender: 'Male',
            ),
          ),
          appointmentsProvider.overrideWith((ref) => AppointmentsNotifier()),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            final mode = ref.watch(themeModeProvider);
            return MaterialApp(
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              themeMode: mode,
              home: const ProfileScreen(),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dark Mode'), findsOneWidget);
    await tester.tap(find.text('Dark Mode'));
    await tester.pumpAndSettle();

    expect(find.text('Deep clinical slate enabled'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Patient Home, Appointments, and Records render cleanly in Dark Mode at 360x780',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final screen in const [
      HomeScreen(),
      AppointmentsScreen(),
      RecordsScreen(),
    ]) {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            initialThemeModeProvider.overrideWithValue(ThemeMode.dark),
            initialSessionProvider.overrideWithValue(
              const SessionState(
                phone: '+919898989898',
                role: UserRole.patient,
                name: 'Adil',
              ),
            ),
            initialUserProfileProvider.overrideWithValue(
              UserProfile(
                fullName: 'Adil',
                phone: '+919898989898',
                dob: DateTime(1995, 1, 1),
                gender: 'Male',
              ),
            ),
            appointmentsProvider.overrideWith((ref) => AppointmentsNotifier()),
            prescriptionsProvider.overrideWith((ref) => PrescriptionsNotifier()),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            home: screen,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Overflow or error on ${screen.runtimeType}',
      );
    }
  });
}
