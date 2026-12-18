import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/notification_preferences_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Notification Preferences configuration screen connected live to Firestore and Riverpod.
class NotificationsSettingsScreen extends ConsumerWidget {
  const NotificationsSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(notificationPreferencesProvider);
    final notifier = ref.read(notificationPreferencesProvider.notifier);

    return Scaffold(
      backgroundColor: context.isDarkMode ? context.canvasBg : AppColors.surface,
      appBar: AppBar(
        backgroundColor: context.isDarkMode ? context.canvasBg : AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: context.textPrimary,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Notification Settings',
          style: AppTextStyles.titleMedium.copyWith(color: context.textPrimary),
        ),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Material(
          color: context.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: context.borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile.adaptive(
                activeTrackColor: context.primaryAccent,
                title: Text(
                  'Appointment Reminders',
                  style: AppTextStyles.titleSmall.copyWith(
                    fontSize: 14,
                    color: context.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'Get notified 24h, 12h, 3h & 30m before scheduled visits',
                  style: AppTextStyles.caption.copyWith(color: context.textMuted),
                ),
                value: prefs.appointmentReminders,
                onChanged: (val) {
                  notifier.updateAppointmentReminders(val);
                },
              ),
              Divider(height: 1, color: context.dividerColor),
              SwitchListTile.adaptive(
                activeTrackColor: context.primaryAccent,
                title: Text(
                  'Prescription & Report Alerts',
                  style: AppTextStyles.titleSmall.copyWith(
                    fontSize: 14,
                    color: context.textPrimary,
                  ),
                ),
                subtitle: Text(
                    'Receive alerts when doctors issue digital records',
                    style: AppTextStyles.caption),
                value: prefs.prescriptionAlerts,
                onChanged: (val) {
                  notifier.updatePrescriptionAlerts(val);
                },
              ),
              Divider(height: 1, color: AppColors.divider),
              SwitchListTile.adaptive(
                activeTrackColor: AppColors.primary,
                title: Text('Clinic Announcements & Health Tips',
                    style: AppTextStyles.titleSmall.copyWith(fontSize: 14)),
                subtitle: Text(
                    'Updates on doctor availability and preventive health guidance',
                    style: AppTextStyles.caption),
                value: prefs.clinicAnnouncements,
                onChanged: (val) {
                  notifier.updateClinicAnnouncements(val);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
