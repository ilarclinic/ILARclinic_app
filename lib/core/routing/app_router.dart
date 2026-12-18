import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/session_provider.dart';
import '../../features/admin/ui/admin_panel_screen.dart';
import '../../features/appointments/ui/appointment_confirmed_screen.dart';
import '../../features/appointments/ui/appointment_detail_screen.dart';
import '../../features/appointments/ui/appointments_screen.dart';
import '../../features/appointments/ui/book_appointment_screen.dart';
import '../../features/auth/ui/create_profile_screen.dart';
import '../../features/auth/ui/otp_screen.dart';
import '../../features/auth/ui/sign_in_screen.dart';
import '../../features/home/ui/doctor_detail_screen.dart';
import '../../features/home/ui/home_screen.dart';
import '../../features/home/ui/notifications_screen.dart';
import '../../features/profile/ui/about_clinic_screen.dart';
import '../../features/profile/ui/delete_account_screen.dart';
import '../../features/profile/ui/edit_profile_screen.dart';
import '../../features/profile/ui/help_support_screen.dart';
import '../../features/profile/ui/legal_documents_screen.dart';
import '../../features/profile/ui/notifications_settings_screen.dart';
import '../../features/profile/ui/profile_screen.dart';
import '../../features/profile/ui/recover_account_screen.dart';
import '../../features/records/ui/records_screen.dart';
import '../../features/splash/ui/animated_splash_screen.dart';
import '../../receptionist/ui/billing/billing_screen.dart';
import '../../receptionist/ui/new_patient/new_patient_screen.dart';
import '../../receptionist/ui/profile/receptionist_profile_screen.dart';
import '../../receptionist/ui/queue/queue_screen.dart';
import '../../receptionist/ui/receptionist_shell.dart';
import '../../receptionist/ui/select_doctor/receptionist_doctor_select_screen.dart';
import '../../receptionist/ui/surgeries/surgeries_screen.dart';
import '../../receptionist/ui/notifications/receptionist_notifications_screen.dart';
import '../../shared/widgets/app_shell.dart';
import '../models/appointment_model.dart';

// Doctor Module Imports
import '../../doctor/ui/doctor_shell.dart';
import '../../doctor/ui/appointments/appointments_screen.dart';
import '../../doctor/ui/notifications/doctor_notifications_tab.dart';
import '../../doctor/ui/patients/patients_screen.dart';
import '../../doctor/ui/patients/patient_detail_screen.dart';
import '../../doctor/ui/consultation/consultation_screen.dart';
import '../../doctor/ui/insights/insights_screen.dart';
import '../../doctor/ui/billing/doctor_billing_screen.dart';
import '../../doctor/ui/pharmacy/pharmacy_screen.dart';
import '../../doctor/ui/pharmacy/add_drug_screen.dart';
import '../../doctor/ui/promotions/promotions_screen.dart';
import '../../doctor/ui/profile/doctor_profile_screen.dart';
import '../../pharmacy/ui/pharmacy_alerts_screen.dart';
import '../../pharmacy/ui/pharmacy_profile_screen.dart';
import '../../pharmacy/ui/pharmacy_shell.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey =
    GlobalKey<NavigatorState>(debugLabel: 'root');

String homeRouteForSession(
  SessionState session, {
  bool hasCompletedProfile = true,
}) {
  if (!session.isAuthenticated) return '/';
  if (session.isAdmin) return '/admin';
  if (session.isDoctor) return '/doctor/appointments';
  if (session.isReceptionist) return '/receptionist/new-patient';
  if (session.isPharmacist) return '/pharmacy/inventory';
  return hasCompletedProfile ? '/home' : '/create-profile';
}

final appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/splash',
  redirect: (BuildContext context, GoRouterState state) {
    final path = state.uri.path;

    try {
      final container = ProviderScope.containerOf(context, listen: false);
      final session = container.read(sessionProvider);
      final hasCompletedProfile = container.read(
        initialHasCompletedProfileProvider,
      );

      // 0. Restored/authenticated user landing on Sign-In or OTP skips straight to their home
      if (session.isAuthenticated && (path == '/' || path == '/otp')) {
        return homeRouteForSession(
          session,
          hasCompletedProfile: hasCompletedProfile,
        );
      }

      // Public / Auth routes are accessible when not authenticated
      if (path == '/splash' ||
          path == '/' ||
          path == '/otp' ||
          path == '/create-profile' ||
          path == '/recover-account' ||
          path == '/admin' ||
          path.startsWith('/legal/')) {
        return null;
      }

      // 1. Guard /doctor routes against non-doctors
      // Note: allow '/doctors/...' which is the public patient doctor-bio screen
      if (path == '/doctor' || (path.startsWith('/doctor/') && !path.startsWith('/doctor/ramprasath') && !path.startsWith('/doctor/anuradha'))) {
        if (!session.isDoctor && !session.isAdmin) {
          if (session.isReceptionist) return '/receptionist/queue';
          if (session.isPharmacist) return '/pharmacy/inventory';
          return '/home';
        }
      }

      // 2. Guard /receptionist routes against non-receptionists
      if (path.startsWith('/receptionist')) {
        if (!session.isReceptionist && !session.isAdmin) {
          if (session.isDoctor) return '/doctor/appointments';
          if (session.isPharmacist) return '/pharmacy/inventory';
          return '/home';
        }
      }

      // 3. Guard /pharmacy routes against non-pharmacists
      if (path == '/pharmacy' || path.startsWith('/pharmacy/')) {
        if (!session.isPharmacist && !session.isAdmin) {
          if (session.isDoctor) return '/doctor/appointments';
          if (session.isReceptionist) return '/receptionist/queue';
          return '/home';
        }
      }
    } catch (_) {}

    return null;
  },
  routes: [
    // ── Animated Brand Splash ──────────────────────────────────────────────
    GoRoute(
      path: '/splash',
      builder: (context, state) => const AnimatedSplashScreen(),
    ),

    // ── Auth routes (outside bottom nav shell) ─────────────────────────────
    GoRoute(
      path: '/',
      builder: (context, state) => const SignInScreen(),
    ),
    GoRoute(
      path: '/otp',
      builder: (context, state) {
        final phone = state.extra as String? ?? '';
        return OtpScreen(phone: phone);
      },
    ),
    GoRoute(
      path: '/create-profile',
      builder: (context, state) => const CreateProfileScreen(),
    ),
    GoRoute(
      path: '/admin',
      builder: (context, state) => const AdminPanelScreen(),
    ),

    // ── Receptionist Root & Doctor Selection Gate ──────────────────────────
    GoRoute(
      path: '/receptionist',
      redirect: (context, state) => '/receptionist/new-patient',
    ),
    GoRoute(
      path: '/receptionist/select-doctor',
      builder: (context, state) => const ReceptionistDoctorSelectScreen(),
    ),

    // ── Receptionist Module Shell Route ────────────────────────────────────
    StatefulShellRoute.indexedStack(
      pageBuilder: (context, state, navigationShell) {
        return NoTransitionPage(
          key: const ValueKey('receptionist_shell'),
          child: ReceptionistShell(navigationShell: navigationShell),
        );
      },
      branches: [
        // Tab 0: New Patient
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/receptionist/new-patient',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const NewPatientScreen(),
              ),
            ),
          ],
        ),

        // Tab 1: Queue
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/receptionist/queue',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const QueueScreen(),
              ),
            ),
          ],
        ),

        // Tab 2: Billing
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/receptionist/billing',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const BillingScreen(),
              ),
            ),
          ],
        ),

        // Tab 3: Surgeries
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/receptionist/surgeries',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const SurgeriesScreen(),
              ),
            ),
          ],
        ),

        // Tab 4: Notifications
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/receptionist/notifications',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const ReceptionistNotificationsScreen(),
              ),
            ),
          ],
        ),

        // Tab 5: Profile
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/receptionist/profile',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const ReceptionistProfileScreen(),
              ),
            ),
          ],
        ),
      ],
    ),

    // ── Doctor Root Redirect ───────────────────────────────────────────────
    GoRoute(
      path: '/doctor',
      redirect: (context, state) => '/doctor/appointments',
    ),

    // ── Receptionist Appointments Route Alias ──────────────────────────────
    GoRoute(
      path: '/receptionist/appointments',
      redirect: (context, state) => '/receptionist/queue',
    ),

    // ── Pharmacist Module Root & Shell Route ───────────────────────────────
    GoRoute(
      path: '/pharmacy',
      redirect: (context, state) => '/pharmacy/inventory',
    ),
    GoRoute(
      path: '/pharmacy/add',
      builder: (context, state) => const AddDrugScreen(
        defaultSpecialty: 'general',
        returnRoute: '/pharmacy/inventory',
      ),
    ),
    StatefulShellRoute.indexedStack(
      pageBuilder: (context, state, navigationShell) {
        return NoTransitionPage(
          key: const ValueKey('pharmacy_shell'),
          child: PharmacyShell(navigationShell: navigationShell),
        );
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/pharmacy/inventory',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const PharmacyScreen(
                  addDrugRoute: '/pharmacy/add',
                  isPharmacistPortal: true,
                ),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/pharmacy/alerts',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const PharmacyAlertsScreen(),
              ),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/pharmacy/profile',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const PharmacyProfileScreen(),
              ),
            ),
          ],
        ),
      ],
    ),

    // ── Doctor Module Shell Route ──────────────────────────────────────────
    StatefulShellRoute.indexedStack(
      pageBuilder: (context, state, navigationShell) {
        return NoTransitionPage(
          key: const ValueKey('doctor_shell'),
          child: DoctorShell(navigationShell: navigationShell),
        );
      },
      branches: [
        // Branch 0: Appointments
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/doctor/appointments',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const DoctorAppointmentsScreen(),
              ),
            ),
          ],
        ),

        // Branch 1: Notifications
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/doctor/notifications',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const DoctorNotificationsTab(),
              ),
            ),
          ],
        ),

        // Branch 2: Patients Directory
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/doctor/patients',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const DoctorPatientsScreen(),
              ),
            ),
          ],
        ),

        // Branch 3: Insights
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/doctor/insights',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const InsightsScreen(),
              ),
            ),
          ],
        ),

        // Branch 4: Billing & Finance
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/doctor/billing',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const DoctorBillingScreen(),
              ),
            ),
          ],
        ),

        // Branch 5: Pharmacy
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/doctor/pharmacy',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const PharmacyScreen(),
              ),
            ),
          ],
        ),

        // Branch 5: Promotions
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/doctor/promotions',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const PromotionsScreen(),
              ),
            ),
          ],
        ),

        // Branch 6: Profile
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/doctor/profile',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const DoctorProfileScreen(),
              ),
            ),
          ],
        ),
      ],
    ),

    // ── Doctor Full-Screen Routes (Outside Shell) ──────────────────────────
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/doctor/patients/:id',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        final tabStr = state.uri.queryParameters['tab'];
        final tab = int.tryParse(tabStr ?? '') ?? 0;
        return DoctorPatientDetailScreen(
          patientId: id,
          initialTabIndex: tab,
        );
      },
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/doctor/consultation/:visitId',
      builder: (context, state) {
        final visitId = state.pathParameters['visitId'] ?? '';
        return DoctorConsultationScreen(visitId: visitId);
      },
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/doctor/pharmacy/add',
      builder: (context, state) => const AddDrugScreen(),
    ),

    // ── 4-Tab Bottom Nav Shell (Patient Portal) ────────────────────────────
    StatefulShellRoute.indexedStack(
      pageBuilder: (context, state, navigationShell) {
        return NoTransitionPage(
          key: const ValueKey('patient_shell'),
          child: AppShell(navigationShell: navigationShell),
        );
      },
      branches: [
        // Tab 0: Home
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const HomeScreen(),
              ),
            ),
          ],
        ),

        // Tab 1: Appointments
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/appointments',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const AppointmentsScreen(),
              ),
            ),
          ],
        ),

        // Tab 2: Records
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/records',
              pageBuilder: (context, state) {
                final tabParam = state.uri.queryParameters['tab'];
                final shakeParam = state.uri.queryParameters['shake'];
                final extraMap = state.extra as Map<String, dynamic>?;

                final tab = int.tryParse(tabParam ?? '') ?? extraMap?['tab'] as int? ?? 0;
                final shake = shakeParam == 'true' || (extraMap?['shake'] == true);

                return NoTransitionPage(
                  key: state.pageKey,
                  child: RecordsScreen(
                    key: ValueKey('records_${tab}_$shake'),
                    initialTabIndex: tab,
                    triggerUploadShake: shake,
                  ),
                );
              },
            ),
          ],
        ),

        // Tab 3: Profile
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/profile',
              pageBuilder: (context, state) => NoTransitionPage(
                key: state.pageKey,
                child: const ProfileScreen(),
              ),
            ),
          ],
        ),
      ],
    ),

    // ── Full-screen App Routes (Above Shell) ────────────────────────────────
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/book',
      builder: (context, state) {
        final doctorId = state.uri.queryParameters['doctorId'];
        return BookAppointmentScreen(initialDoctorId: doctorId);
      },
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/book/confirm',
      builder: (context, state) {
        final apt = state.extra as Appointment;
        return AppointmentConfirmedScreen(appointment: apt);
      },
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/appointments/:id',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        return AppointmentDetailScreen(appointmentId: id);
      },
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/doctors/:id',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        return DoctorDetailScreen(doctorId: id);
      },
    ),
    // Fallback/alias for singular '/doctor/:id' when not a doctor portal module
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/doctor/:id',
      redirect: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        const doctorShellReserved = [
          'appointments',
          'notifications',
          'patients',
          'insights',
          'billing',
          'pharmacy',
          'promotions',
          'profile',
          'consultation',
        ];
        if (!doctorShellReserved.contains(id)) {
          return '/doctors/$id';
        }
        return null;
      },
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/notifications',
      redirect: (context, state) {
        try {
          final container = ProviderScope.containerOf(context, listen: false);
          final session = container.read(sessionProvider);
          if (session.isReceptionist) {
            return '/receptionist/notifications';
          }
          if (session.isDoctor) {
            return '/doctor/notifications';
          }
        } catch (_) {}
        return null;
      },
      builder: (context, state) => const NotificationsScreen(),
    ),

    // ── Profile Sub-screens ────────────────────────────────────────────────
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/profile/edit',
      builder: (context, state) => const EditProfileScreen(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/profile/about',
      builder: (context, state) => const AboutClinicScreen(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/profile/help',
      builder: (context, state) => const HelpSupportScreen(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/profile/notifications',
      builder: (context, state) => const NotificationsSettingsScreen(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/profile/delete-account',
      builder: (context, state) => const DeleteAccountScreen(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/recover-account',
      builder: (context, state) {
        final args = state.extra as RecoverAccountArgs?;
        return RecoverAccountScreen(
          args: args ??
              RecoverAccountArgs(
                phone: '',
                uid: '',
                scheduledDeletionAt:
                    DateTime.now().add(const Duration(days: 30)),
                daysRemaining: 30,
              ),
        );
      },
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/legal/privacy',
      builder: (context, state) => const LegalDocumentsScreen(initialTab: 0),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/legal/data-usage',
      builder: (context, state) => const LegalDocumentsScreen(initialTab: 1),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/legal/terms',
      builder: (context, state) => const LegalDocumentsScreen(initialTab: 2),
    ),
  ],
);
