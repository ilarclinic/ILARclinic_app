import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// Utility to ensure strict role-based navigation isolation.
/// Prevents cross-role navigation breaches (e.g. Receptionist accessing Doctor module,
/// or Patient accessing Doctor/Receptionist screens).
class NotificationRouteResolver {
  static const Set<String> shellRoutes = {
    '/home',
    '/appointments',
    '/records',
    '/profile',
    '/receptionist/new-patient',
    '/receptionist/queue',
    '/receptionist/billing',
    '/receptionist/surgeries',
    '/receptionist/notifications',
    '/receptionist/profile',
    '/doctor/appointments',
    '/doctor/notifications',
    '/doctor/patients',
    '/doctor/insights',
    '/doctor/billing',
    '/doctor/pharmacy',
    '/doctor/promotions',
    '/doctor/profile',
  };

  /// Returns true if the target destination is a primary tab in a StatefulShellRoute.
  static bool isShellRoute(String route) => shellRoutes.contains(route);

  /// Performs safe role-aware navigation:
  /// Uses go() for primary shell branch tabs to avoid duplicate page keys in Navigator,
  /// and push() for sub-screens / detail screens.
  static void navigate(BuildContext context, String targetRoute) {
    if (isShellRoute(targetRoute)) {
      context.go(targetRoute);
    } else {
      context.push(targetRoute);
    }
  }

  /// Resolves a guaranteed role-safe destination route for a tapped notification.
  static String resolve({
    required String currentRole,
    required String notifType,
    String? rawActionRoute,
    Map<String, dynamic>? data,
  }) {
    // ── RECEPTIONIST ROLE ──────────────────────────────────────────────────
    if (currentRole == 'receptionist') {
      // Map legacy or misdirected routes
      if (rawActionRoute == '/receptionist/appointments') {
        return '/receptionist/queue';
      }
      if (rawActionRoute == '/notifications') {
        return '/receptionist/notifications';
      }

      // If the route is already a valid receptionist route, allow it
      if (rawActionRoute != null &&
          rawActionRoute.startsWith('/receptionist') &&
          rawActionRoute != '/receptionist/appointments') {
        return rawActionRoute;
      }

      // Map by notification category to receptionist tabs:
      if (notifType.startsWith('bill') || notifType == 'rx_issued') {
        return '/receptionist/billing';
      }
      if (notifType == 'patient_registered_online') {
        return '/receptionist/new-patient';
      }
      if (notifType == 'surgery_advised') {
        return '/receptionist/surgeries';
      }
      if (notifType.startsWith('booking') ||
          notifType == 'bell_call' ||
          notifType == 'report_uploaded' ||
          notifType == 'walk_in_added' ||
          notifType == 'follow_up_reminder_receptionist') {
        return '/receptionist/queue';
      }
      return '/receptionist/queue';
    }

    // ── DOCTOR ROLE ────────────────────────────────────────────────────────
    if (currentRole == 'doctor') {
      if (rawActionRoute == '/notifications') {
        return '/doctor/notifications';
      }

      // If the route is already a valid doctor route, allow it
      if (rawActionRoute != null && rawActionRoute.startsWith('/doctor')) {
        return rawActionRoute;
      }

      // Map by category to doctor tabs:
      if (notifType.startsWith('booking') ||
          notifType == 'walk_in_added' ||
          notifType == 'patient_checked_in' ||
          notifType == 'queue_cleared') {
        return '/doctor/appointments';
      }
      if (notifType == 'report_uploaded' ||
          notifType.startsWith('bill') ||
          notifType == 'patient_registered_new' ||
          notifType == 'follow_up_reminder_doctor') {
        final phone = data?['patientPhone'];
        if (phone != null && phone.toString().isNotEmpty) {
          return '/doctor/patients/$phone';
        }
        return '/doctor/patients';
      }
      if (notifType == 'rx_issued' || notifType == 'consultation_completed') {
        return '/doctor/appointments';
      }
      return '/doctor/appointments';
    }

    // ── PATIENT ROLE ───────────────────────────────────────────────────────
    // Prevent patient from accessing any doctor or receptionist route
    if (rawActionRoute != null &&
        (rawActionRoute.startsWith('/doctor') ||
            rawActionRoute.startsWith('/receptionist') ||
            rawActionRoute.startsWith('/admin'))) {
      if (notifType.startsWith('booking') ||
          notifType == 'follow_up_reminder_patient') {
        final aptId = data?['appointmentId'];
        return aptId != null ? '/appointments/$aptId' : '/appointments';
      }
      if (notifType.startsWith('bill')) {
        return '/records?tab=1';
      }
      if (notifType == 'rx_issued' || notifType == 'report_uploaded') {
        return '/records';
      }
      return '/home';
    }

    // Default safe fallback for patient
    if (rawActionRoute != null && rawActionRoute.isNotEmpty) {
      return rawActionRoute;
    }
    return '/home';
  }
}
