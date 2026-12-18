import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'core/models/notification_item_rx.dart';
import 'core/providers/appointments_provider.dart';
import 'core/providers/language_provider.dart';
import 'core/providers/live_notifications_provider.dart';
import 'core/providers/session_provider.dart';
import 'core/providers/theme_provider.dart';
import 'core/providers/user_provider.dart';
import 'core/routing/notification_route_resolver.dart';
import 'core/services/notification_banner_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/patient_notification_popup_tracker.dart';
import 'core/services/session_persistence_service.dart';
import 'doctor/providers/doctor_session_provider.dart';
import 'features/backend/auth_service.dart';
import 'firebase_options.dart';
import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Lock to portrait — clinical apps don't need landscape.
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await NotificationService().initialize();
  } catch (e) {
    debugPrint('Firebase/Notification initialization notice: $e');
  }

  final savedSnapshot = await SessionPersistenceService.loadSavedSession();
  final savedLanguage = await LanguageNotifier.loadSavedLanguage();
  final savedThemeMode = await ThemeModeNotifier.loadSavedThemeMode();

  runApp(
    ProviderScope(
      overrides: [
        initialLanguageProvider.overrideWithValue(savedLanguage),
        initialThemeModeProvider.overrideWithValue(savedThemeMode),
        if (savedSnapshot != null) ...[
          initialSessionProvider.overrideWithValue(savedSnapshot.session),
          initialHasCompletedProfileProvider.overrideWithValue(
            savedSnapshot.hasCompletedProfile,
          ),
          if (savedSnapshot.userProfile != null)
            initialUserProfileProvider.overrideWithValue(
              savedSnapshot.userProfile!,
            ),
        ],
      ],
      child: const IlarClinicApp(),
    ),
  );
}

class IlarClinicApp extends ConsumerStatefulWidget {
  const IlarClinicApp({super.key});

  @override
  ConsumerState<IlarClinicApp> createState() => _IlarClinicAppState();
}

class _IlarClinicAppState extends ConsumerState<IlarClinicApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreSessionData());
  }

  Future<void> _restoreSessionData() async {
    if (!mounted) return;
    final session = ref.read(sessionProvider);
    if (!session.isAuthenticated) return;

    if (session.isDoctor) {
      if (SessionNotifier.isAnuradhaPhone(session.phone)) {
        ref.read(doctorSessionProvider.notifier).switchDoctor('anuradha');
      } else {
        ref.read(doctorSessionProvider.notifier).switchDoctor('ramprasath');
      }
      await AuthService().ensureStaffSignedIn(session.phone);
    } else if (session.isReceptionist ||
        session.isPharmacist ||
        session.isAdmin) {
      await AuthService().ensureStaffSignedIn(session.phone);
    } else if (session.isPatient) {
      await ref
          .read(appointmentsProvider.notifier)
          .loadForPatient(session.phone);
    }
  }

  Future<void> _handlePatientNotificationStream(
    AsyncValue<List<NotificationItemRx>>? previous,
    AsyncValue<List<NotificationItemRx>> next,
  ) async {
    final session = ref.read(sessionProvider);
    if (!session.isAuthenticated || !session.isPatient) return;

    final currentItems = next.valueOrNull;
    if (currentItems == null || currentItems.isEmpty) return;

    final isInitialLoad = previous == null || previous.isLoading;
    final previousIds = previous?.valueOrNull?.map((e) => e.id).toSet();

    final toPopup = await PatientNotificationPopupTracker.filterAndMarkNew(
      currentItems: currentItems,
      isInitialLoad: isInitialLoad,
      previousIds: previousIds,
    );
    if (!mounted || toPopup.isEmpty) return;

    for (final item in toPopup) {
      NotificationService().showLocalNotification(
        title: item.title,
        body: item.message,
        priority: item.priority,
      );

      WidgetsBinding.instance.addPostFrameCallback((_) {
        final navContext = appRouter.routerDelegate.navigatorKey.currentContext;
        if (navContext == null || !navContext.mounted) return;
        NotificationBannerService.showFloatingBanner(
          navContext,
          notification: item,
          onTap: () {
            final target = NotificationRouteResolver.resolve(
              currentRole: 'patient',
              notifType: item.type,
              rawActionRoute: item.actionRoute,
              data: item.data,
            );
            NotificationRouteResolver.navigate(navContext, target);
          },
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Root-level patient notification listener so alerts pop on ANY screen
    // (including pushed routes) and surface missed decisions upon login/resume.
    ref.listen<AsyncValue<List<NotificationItemRx>>>(
      liveNotificationsStreamProvider,
      _handlePatientNotificationStream,
    );

    final session = ref.watch(sessionProvider);
    final patientThemeMode = ref.watch(themeModeProvider);
    final effectiveThemeMode =
        (session.isAuthenticated && session.isPatient)
            ? patientThemeMode
            : ThemeMode.light;

    return MaterialApp.router(
      title: 'ILAR Clinic',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: effectiveThemeMode,
      routerConfig: appRouter,
    );
  }
}
