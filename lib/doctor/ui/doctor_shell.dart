import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/models/notification_item_rx.dart';
import '../../core/providers/live_notifications_provider.dart';
import '../../core/providers/session_provider.dart';
import '../../core/routing/notification_route_resolver.dart';
import '../../core/services/follow_up_reminder_service.dart';
import '../../core/services/notification_banner_service.dart';
import '../../core/services/notification_service.dart';
import '../../receptionist/ui/breakpoints.dart';
import '../../receptionist/ui/shared/rx_ui.dart';
import '../../shared/widgets/app_logo.dart';
import '../providers/doctor_session_provider.dart';
import '../providers/patient_bills_provider.dart';

class DoctorShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const DoctorShell({super.key, required this.navigationShell});

  void _onItemTapped(BuildContext context, int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doctor = ref.watch(doctorSessionProvider);
    final pendingBillCount = ref.watch(pendingBillReviewCountProvider);
    final isPhone = RxBreakpoints.isPhone(context);
    final isTablet = RxBreakpoints.isTablet(context);

    // Scan for pending 1-day advance follow-up reminder emails
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FollowUpReminderService.checkAndSendPendingReminders();
    });

    // Live notification listener to pop up notifications for Doctor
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

            // Pop in-app banner on desktop / all platforms
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) {
                NotificationBannerService.showFloatingBanner(
                  context,
                  notification: item,
                  onTap: () {
                    final target = NotificationRouteResolver.resolve(
                      currentRole: 'doctor',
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

    final docInitial = () {
      final trimmed = doctor.name.replaceFirst(RegExp(r'^Dr\.\s*', caseSensitive: false), '').trim();
      return trimmed.isNotEmpty ? trimmed[0].toUpperCase() : 'D';
    }();

    // ── Phone Layout (< 600px) ──────────────────────────────────────────────
    if (isPhone) {
      return Scaffold(
        backgroundColor: RxTokens.canvasBg,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0.5,
          titleSpacing: 16,
          title: Row(
            children: [
              const AppLogo(size: 32),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ILAR Clinic',
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF034DA2),
                    ),
                  ),
                  Text(
                    doctor.name,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.notifications_none_rounded, color: Color(0xFF034DA2)),
                  tooltip: 'Notifications',
                  onPressed: () => _onItemTapped(context, 1),
                ),
                Consumer(
                  builder: (context, ref, child) {
                    final count = ref.watch(unreadNotificationsCountProvider);
                    if (count == 0) return const SizedBox.shrink();
                    return Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Color(0xFFDC2626),
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '$count',
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            PopupMenuButton<String>(
              tooltip: 'Doctor Menu',
              icon: CircleAvatar(
                radius: 17,
                backgroundColor: const Color(0xFF034DA2),
                child: Text(
                  docInitial,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              onSelected: (val) {
                if (val == 'profile') {
                  _onItemTapped(context, 6);
                } else if (val == 'promo') {
                  _onItemTapped(context, 5);
                } else if (val == 'logout') {
                  _confirmLogout(context, ref);
                }
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(
                  value: 'profile',
                  child: Row(
                    children: [
                      Icon(
                        Icons.person_outline_rounded,
                        size: 20,
                        color: Color(0xFF475569),
                      ),
                      SizedBox(width: 10),
                      Text('Doctor Profile'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'promo',
                  child: Row(
                    children: [
                      Icon(
                        Icons.campaign_outlined,
                        size: 20,
                        color: Color(0xFF475569),
                      ),
                      SizedBox(width: 10),
                      Text('Promotions'),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'logout',
                  child: Row(
                    children: [
                      Icon(
                        Icons.logout_rounded,
                        size: 20,
                        color: Color(0xFFDC2626),
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Log Out',
                        style: TextStyle(
                          color: Color(0xFFDC2626),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        body: navigationShell,
        bottomNavigationBar: NavigationBar(
          height: 62,
          labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
          selectedIndex: () {
            final idx = navigationShell.currentIndex;
            if (idx == 0) return 0;
            if (idx == 2) return 1;
            if (idx == 3) return 2;
            if (idx == 4) return 3;
            return 0;
          }(),
          onDestinationSelected: (idx) {
            if (idx == 0) _onItemTapped(context, 0);
            if (idx == 1) _onItemTapped(context, 2);
            if (idx == 2) _onItemTapped(context, 3);
            if (idx == 3) _onItemTapped(context, 4);
          },
          backgroundColor: Colors.white,
          elevation: 3,
          indicatorColor: const Color(0xFFEBF3FC),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(
                Icons.calendar_month_rounded,
                color: Color(0xFF034DA2),
              ),
              label: 'Appts',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: pendingBillCount > 0,
                label: Text('$pendingBillCount'),
                child: const Icon(Icons.people_outline_rounded),
              ),
              selectedIcon: Badge(
                isLabelVisible: pendingBillCount > 0,
                label: Text('$pendingBillCount'),
                child: const Icon(
                  Icons.people_rounded,
                  color: Color(0xFF034DA2),
                ),
              ),
              label: 'Patients',
            ),
            NavigationDestination(
              icon: Icon(Icons.insights_rounded),
              selectedIcon: Icon(
                Icons.insights_rounded,
                color: Color(0xFF034DA2),
              ),
              label: 'Insights',
            ),
            NavigationDestination(
              icon: Icon(Icons.local_pharmacy_outlined),
              selectedIcon: Icon(
                Icons.local_pharmacy_rounded,
                color: Color(0xFF034DA2),
              ),
              label: 'Pharmacy',
            ),
          ],
        ),
      );
    }

    // ── Tablet Layout (600 - 1023px) ────────────────────────────────────────
    if (isTablet) {
      return Scaffold(
        backgroundColor: RxTokens.canvasBg,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0.5,
          title: Text(
            'ILAR Clinic · ${doctor.name}',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF0F172A),
            ),
          ),
          actions: [
            Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.notifications_none_rounded, color: Color(0xFF034DA2)),
                  tooltip: 'Notifications',
                  onPressed: () => _onItemTapped(context, 1),
                ),
                Consumer(
                  builder: (context, ref, child) {
                    final count = ref.watch(unreadNotificationsCountProvider);
                    if (count == 0) return const SizedBox.shrink();
                    return Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Color(0xFFDC2626),
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '$count',
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            IconButton(
              icon: const Icon(
                Icons.logout_rounded,
                color: Color(0xFFDC2626),
                size: 20,
              ),
              tooltip: 'Log Out',
              onPressed: () => _confirmLogout(context, ref),
            ),
            PopupMenuButton<String>(
              tooltip: 'More',
              icon: CircleAvatar(
                radius: 17,
                backgroundColor: const Color(0xFF034DA2),
                child: Text(
                  doctor.name.isNotEmpty ? doctor.name[4] : 'D',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              onSelected: (val) {
                if (val == 'promo') {
                  _onItemTapped(context, 5);
                } else if (val == 'profile') {
                  _onItemTapped(context, 6);
                } else if (val == 'logout') {
                  _confirmLogout(context, ref);
                }
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(value: 'promo', child: Text('Promotions')),
                const PopupMenuItem(
                  value: 'profile',
                  child: Text('Doctor Profile'),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'logout',
                  child: Row(
                    children: [
                      Icon(
                        Icons.logout_rounded,
                        size: 20,
                        color: Color(0xFFDC2626),
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Log Out',
                        style: TextStyle(
                          color: Color(0xFFDC2626),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
          ],
        ),
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: () {
                final idx = navigationShell.currentIndex;
                if (idx == 0) return 0;
                if (idx == 1) return 1;
                if (idx == 2) return 2;
                if (idx == 3) return 3;
                if (idx == 4) return 4;
                return 0;
              }(),
              onDestinationSelected: (idx) => _onItemTapped(context, idx),
              labelType: NavigationRailLabelType.all,
              backgroundColor: Colors.white,
              indicatorColor: const Color(0xFFEBF3FC),
              destinations: [
                const NavigationRailDestination(
                  icon: Icon(Icons.calendar_month_outlined),
                  selectedIcon: Icon(
                    Icons.calendar_month_rounded,
                    color: Color(0xFF034DA2),
                  ),
                  label: Text('Appts'),
                ),
                NavigationRailDestination(
                  icon: Consumer(
                    builder: (context, ref, child) {
                      final count = ref.watch(unreadNotificationsCountProvider);
                      return Badge(
                        isLabelVisible: count > 0,
                        label: Text('$count'),
                        child: const Icon(Icons.notifications_none_rounded),
                      );
                    },
                  ),
                  selectedIcon: Consumer(
                    builder: (context, ref, child) {
                      final count = ref.watch(unreadNotificationsCountProvider);
                      return Badge(
                        isLabelVisible: count > 0,
                        label: Text('$count'),
                        child: const Icon(
                          Icons.notifications_rounded,
                          color: Color(0xFF034DA2),
                        ),
                      );
                    },
                  ),
                  label: const Text('Alerts'),
                ),
                NavigationRailDestination(
                  icon: Badge(
                    isLabelVisible: pendingBillCount > 0,
                    label: Text('$pendingBillCount'),
                    child: const Icon(Icons.people_outline_rounded),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: pendingBillCount > 0,
                    label: Text('$pendingBillCount'),
                    child: const Icon(
                      Icons.people_rounded,
                      color: Color(0xFF034DA2),
                    ),
                  ),
                  label: const Text('Patients'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.insights_rounded),
                  selectedIcon: Icon(
                    Icons.insights_rounded,
                    color: Color(0xFF034DA2),
                  ),
                  label: Text('Insights'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.local_pharmacy_outlined),
                  selectedIcon: Icon(
                    Icons.local_pharmacy_rounded,
                    color: Color(0xFF034DA2),
                  ),
                  label: Text('Pharmacy'),
                ),
              ],
            ),
            const VerticalDivider(
              thickness: 1,
              width: 1,
              color: Color(0xFFE2E8F0),
            ),
            Expanded(child: navigationShell),
          ],
        ),
      );
    }

    // ── Desktop Layout (>= 1024px) ──────────────────────────────────────────
    return Scaffold(
      backgroundColor: RxTokens.canvasBg,
      body: Row(
        children: [
          Container(
            width: 240,
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(right: BorderSide(color: Color(0xFFCBD5E1))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Logo
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 22,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: const Color(0xFF034DA2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Center(
                          child: Text(
                            'I',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ILAR Clinic',
                              style: GoogleFonts.inter(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              'Doctor Portal',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: const Color(0xFF64748B),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFE2E8F0)),
                const SizedBox(height: 12),

                // Navigation Items (All 6 in order)
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      _SidebarNavItem(
                        icon: Icons.calendar_month_outlined,
                        label: 'Appointments',
                        isSelected: navigationShell.currentIndex == 0,
                        onTap: () => _onItemTapped(context, 0),
                      ),
                      Consumer(
                        builder: (context, ref, child) {
                          final count = ref.watch(unreadNotificationsCountProvider);
                          return _SidebarNavItem(
                            icon: Icons.notifications_none_rounded,
                            label: 'Notifications',
                            badgeCount: count,
                            isSelected: navigationShell.currentIndex == 1,
                            onTap: () => _onItemTapped(context, 1),
                          );
                        },
                      ),
                      _SidebarNavItem(
                        icon: Icons.people_outline_rounded,
                        label: 'Patients',
                        badgeCount: pendingBillCount,
                        isSelected: navigationShell.currentIndex == 2,
                        onTap: () => _onItemTapped(context, 2),
                      ),
                      _SidebarNavItem(
                        icon: Icons.insights_rounded,
                        label: 'Insights',
                        isSelected: navigationShell.currentIndex == 3,
                        onTap: () => _onItemTapped(context, 3),
                      ),
                      _SidebarNavItem(
                        icon: Icons.local_pharmacy_outlined,
                        label: 'Pharmacy',
                        isSelected: navigationShell.currentIndex == 4,
                        onTap: () => _onItemTapped(context, 4),
                      ),
                      _SidebarNavItem(
                        icon: Icons.campaign_outlined,
                        label: 'Promotions',
                        isSelected: navigationShell.currentIndex == 5,
                        onTap: () => _onItemTapped(context, 5),
                      ),
                      _SidebarNavItem(
                        icon: Icons.person_outline_rounded,
                        label: 'Profile',
                        isSelected: navigationShell.currentIndex == 6,
                        onTap: () => _onItemTapped(context, 6),
                      ),
                    ],
                  ),
                ),

                const Divider(height: 1, color: Color(0xFFE2E8F0)),

                // Doctor Footer Card
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _onItemTapped(context, 5),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: const Color(0xFF034DA2),
                            child: Text(
                              doctor.name.isNotEmpty ? doctor.name[4] : 'D',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  doctor.name,
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF0F172A),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  doctor.isOrtho
                                      ? 'Orthopaedics'
                                      : "Women's Health",
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: const Color(0xFF64748B),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.logout_rounded,
                              size: 18,
                              color: Color(0xFFDC2626),
                            ),
                            tooltip: 'Log Out',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () => _confirmLogout(context, ref),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _confirmLogout(context, ref),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFECACA)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.logout_rounded,
                            size: 16,
                            color: Color(0xFFDC2626),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Log Out',
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFFDC2626),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: navigationShell),
        ],
      ),
    );
  }

  void _confirmLogout(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Log Out?',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF0F172A),
          ),
        ),
        content: Text(
          'Are you sure you want to end your doctor session and return to the login screen?',
          style: GoogleFonts.inter(fontSize: 13.5, color: const Color(0xFF64748B)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Stay',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.logout_rounded, size: 16),
            label: Text(
              'Log Out',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              ref.read(sessionProvider.notifier).signOut();
              context.go('/');
            },
          ),
        ],
      ),
    );
  }
}

class _SidebarNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final int badgeCount;
  final VoidCallback onTap;

  const _SidebarNavItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    this.badgeCount = 0,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: isSelected ? const Color(0xFFE8F1FC) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: isSelected
                      ? const Color(0xFF034DA2)
                      : const Color(0xFF64748B),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected
                          ? const Color(0xFF034DA2)
                          : const Color(0xFF334155),
                    ),
                  ),
                ),
                if (badgeCount > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDC2626),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$badgeCount',
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
