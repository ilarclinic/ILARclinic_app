import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/providers/session_provider.dart';
import 'package:ilarclinic/core/providers/user_provider.dart';
import 'package:ilarclinic/core/routing/app_router.dart';
import 'package:ilarclinic/core/services/session_persistence_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Persistent Auth Session Tests', () {
    test('patient login and profile persist across simulated app restart', () async {
      // 1. User logs in & saves profile in Session 1
      final container1 = ProviderContainer();
      container1.read(sessionProvider.notifier).signIn(
            rawPhone: '9876500001',
            uid: 'uid_pt_1',
            name: 'Meera Nair',
            hasCompletedProfile: true,
          );
      container1.read(userProvider.notifier).updateFromAuth(
            fullName: 'Meera Nair',
            dob: DateTime(1995, 4, 12),
            gender: 'Female',
            email: 'meera@example.com',
          );

      // Wait for async SharedPreferences writes to flush
      await Future<void>.delayed(const Duration(milliseconds: 50));
      container1.dispose();

      // 2. Simulate app kill + cold relaunch
      final restored = await SessionPersistenceService.loadSavedSession();
      expect(restored, isNotNull);
      expect(restored!.session.isAuthenticated, isTrue);
      expect(restored.session.role, UserRole.patient);
      expect(restored.session.phone, '+919876500001');
      expect(restored.session.uid, 'uid_pt_1');
      expect(restored.hasCompletedProfile, isTrue);
      expect(restored.userProfile, isNotNull);
      expect(restored.userProfile!.fullName, 'Meera Nair');
      expect(restored.userProfile!.gender, 'Female');

      final container2 = ProviderContainer(
        overrides: [
          initialSessionProvider.overrideWithValue(restored.session),
          initialHasCompletedProfileProvider.overrideWithValue(
            restored.hasCompletedProfile,
          ),
          if (restored.userProfile != null)
            initialUserProfileProvider.overrideWithValue(restored.userProfile!),
        ],
      );
      addTearDown(container2.dispose);

      expect(container2.read(sessionProvider).isPatient, isTrue);
      expect(container2.read(userProvider).fullName, 'Meera Nair');
      expect(
        homeRouteForSession(
          container2.read(sessionProvider),
          hasCompletedProfile: container2.read(
            initialHasCompletedProfileProvider,
          ),
        ),
        '/home',
      );
    });

    test('new patient who has not completed profile resumes at /create-profile', () async {
      final container = ProviderContainer();
      container.read(sessionProvider.notifier).signIn(
            rawPhone: '9111222333',
            hasCompletedProfile: false,
          );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      container.dispose();

      final restored = await SessionPersistenceService.loadSavedSession();
      expect(restored, isNotNull);
      expect(restored!.hasCompletedProfile, isFalse);
      expect(
        homeRouteForSession(
          restored.session,
          hasCompletedProfile: restored.hasCompletedProfile,
        ),
        '/create-profile',
      );
    });

    test('doctor, receptionist, and admin sessions restore and resolve home routes', () async {
      // Doctor
      final c1 = ProviderContainer();
      c1.read(sessionProvider.notifier).signIn(rawPhone: '8888888888');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      c1.dispose();
      var restored = await SessionPersistenceService.loadSavedSession();
      expect(restored!.session.isDoctor, isTrue);
      expect(homeRouteForSession(restored.session), '/doctor/appointments');

      // Receptionist
      final c2 = ProviderContainer();
      c2.read(sessionProvider.notifier).signIn(rawPhone: '9090909090');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      c2.dispose();
      restored = await SessionPersistenceService.loadSavedSession();
      expect(restored!.session.isReceptionist, isTrue);
      expect(
        homeRouteForSession(restored.session),
        '/receptionist/new-patient',
      );

      // Admin
      final c3 = ProviderContainer();
      c3.read(sessionProvider.notifier).signIn(rawPhone: '9360769576');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      c3.dispose();
      restored = await SessionPersistenceService.loadSavedSession();
      expect(restored!.session.isAdmin, isTrue);
      expect(homeRouteForSession(restored.session), '/admin');
    });

    test('explicit signOut clears persisted session so next launch starts unauthenticated', () async {
      final container = ProviderContainer();
      container.read(sessionProvider.notifier).signIn(rawPhone: '9876500001');
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(await SessionPersistenceService.loadSavedSession(), isNotNull);

      await container.read(sessionProvider.notifier).signOut();
      expect(container.read(sessionProvider).isAuthenticated, isFalse);
      expect(await SessionPersistenceService.loadSavedSession(), isNull);
      expect(homeRouteForSession(container.read(sessionProvider)), '/');
      container.dispose();
    });

    testWidgets('appRouter redirects hydrated admin session from / straight to /admin', (tester) async {
      const adminSession = SessionState(
        phone: '+919360769576',
        role: UserRole.admin,
        name: 'Clinic Admin',
        uid: 'admin_1',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            initialSessionProvider.overrideWithValue(adminSession),
          ],
          child: MaterialApp.router(routerConfig: appRouter),
        ),
      );
      await tester.pumpAndSettle();

      // Should have bypassed SignInScreen and landed on AdminPanelScreen
      expect(find.text('Enter mobile number'), findsNothing);
      expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
    });
  });
}
