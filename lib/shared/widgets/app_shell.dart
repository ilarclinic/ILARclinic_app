import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/models/notification_item_rx.dart';
import '../../core/providers/live_notifications_provider.dart';
import '../../core/routing/notification_route_resolver.dart';
import '../../core/services/notification_banner_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_colors.dart';

/// Floating dark pill bottom navigation shell matching the reference UI.
class AppShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const AppShell({
    super.key,
    required this.navigationShell,
  });

  void _onTap(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(appLocalizationsProvider);
    // Live notification listener to pop up notifications for Patient
    ref.listen<AsyncValue<List<NotificationItemRx>>>(
      liveNotificationsStreamProvider,
      (previous, next) {
        final prevItems = previous?.value ?? [];
        final nextItems = next.value ?? [];
        if (prevItems.isEmpty && nextItems.isNotEmpty) {
          return; // Initial stream attach
        }
        for (final item in nextItems) {
          final isNew = !prevItems.any((p) => p.id == item.id);
          if (isNew && !item.isRead && DateTime.now().difference(item.createdAt).inMinutes < 10) {
            NotificationService().showLocalNotification(
              title: item.title,
              body: item.message,
              priority: item.priority,
            );

            // Pop in-app banner
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) {
                NotificationBannerService.showFloatingBanner(
                  context,
                  notification: item,
                  onTap: () {
                    final target = NotificationRouteResolver.resolve(
                      currentRole: 'patient',
                      notifType: item.type,
                      rawActionRoute: item.actionRoute,
                      data: item.data,
                    );
                    NotificationRouteResolver.navigate(context, target);
                  },
                );
              }
            });
          }
        }
      },
    );

    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final isKeyboardOpen = bottomInset > 100;

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Stack(
        children: [
          // Content of current active tab
          Positioned.fill(
            child: navigationShell,
          ),

          // Floating dark pill nav bar (hidden when soft keyboard is up)
          if (!isKeyboardOpen)
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16, left: 20, right: 20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.darkPillNav,
                      borderRadius: BorderRadius.circular(40),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.28),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _NavItem(
                          icon: Icons.home_rounded,
                          label: l10n.navHome,
                          isSelected: navigationShell.currentIndex == 0,
                          onTap: () => _onTap(0),
                        ),
                        _NavItem(
                          icon: Icons.calendar_today_rounded,
                          label: l10n.navAppointments,
                          isSelected: navigationShell.currentIndex == 1,
                          onTap: () => _onTap(1),
                        ),
                        _NavItem(
                          icon: Icons.folder_outlined,
                          label: l10n.navRecords,
                          isSelected: navigationShell.currentIndex == 2,
                          onTap: () => _onTap(2),
                        ),
                        _NavItem(
                          icon: Icons.person_outline_rounded,
                          label: l10n.navProfile,
                          isSelected: navigationShell.currentIndex == 3,
                          onTap: () => _onTap(3),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(
          horizontal: isSelected ? 16 : 14,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? Colors.white.withValues(alpha: 0.16)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.5),
            ),
            if (isSelected) ...[
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
