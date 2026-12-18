import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/models/notification_item_rx.dart';
import '../../../core/providers/doctors_schedule_provider.dart';
import '../../../core/providers/live_notifications_provider.dart';
import '../../../core/providers/session_provider.dart';
import '../../../core/routing/notification_route_resolver.dart';
import '../../../core/services/notification_banner_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/app_logo.dart';
import 'breakpoints.dart';
import '../providers/receptionist_doctor_scope_provider.dart';
import '../providers/receptionist_providers.dart';
import '../../doctor/data/models/bell_call_rx.dart';
import '../../doctor/providers/doctor_providers.dart';

class ReceptionistShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const ReceptionistShell({
    super.key,
    required this.navigationShell,
  });

  void _onItemTapped(BuildContext context, int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staff = ref.watch(staffStreamProvider).value;
    final rawName = staff?.name.trim() ?? '';
    final staffName =
        (rawName.isEmpty || rawName.toLowerCase() == 'priya')
            ? 'Receptionist'
            : rawName;
    final activeScope = ref.watch(receptionistDoctorScopeProvider);
    final unseenBills = ref.watch(unseenPendingBillsCountProvider);
    final surgeriesNeedingDate = ref.watch(surgeriesNeedingDateCountProvider);
    final activeBell = ref.watch(activeBellCallStreamProvider).valueOrNull;

    // Listen for call bell alerts from doctor to ring the doorbell chime
    ref.listen<AsyncValue<BellCallRx?>>(activeBellCallStreamProvider, (prev, next) {
      final prevBell = prev?.valueOrNull;
      final currentBell = next.valueOrNull;
      if (currentBell != null && currentBell.isRinging) {
        if (prevBell == null || prevBell.id != currentBell.id || !prevBell.isRinging) {
          SoundService.playDoorbellChime();
        }
      } else if (prevBell != null && prevBell.isRinging) {
        SoundService.stopDoorbellChime();
      }
    });

    // Live notification listener to pop up notifications for Receptionist
    ref.listen<AsyncValue<List<NotificationItemRx>>>(
      liveNotificationsStreamProvider,
      (previous, next) {
        if (previous == null || previous.isLoading) {
          return;
        }
        final prevItems = previous.value ?? [];
        final nextItems = next.value ?? [];
        for (final item in nextItems) {
          if (item.recipientRole != 'receptionist' &&
              item.recipientRole != 'all_staff' &&
              item.recipientRole != 'all') {
            continue;
          }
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
                      currentRole: 'receptionist',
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

    final isPhone = RxBreakpoints.isPhone(context);
    final isTablet = RxBreakpoints.isTablet(context);

    // ── Phone Layout (< 600px) ──────────────────────────────────────────────
    if (isPhone) {
      return Scaffold(
        backgroundColor: AppColors.background,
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
                    style: AppTextStyles.titleSmall.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _showDoctorSwitcherSheet(context, ref),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            activeScope.hasChosenOnLogin
                                ? activeScope.displayLabel
                                : '$staffName · All Doctors',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption.copyWith(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 14,
                          color: AppColors.primary,
                        ),
                      ],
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
                  onPressed: () => _onItemTapped(context, 4),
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
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: IconButton(
                tooltip: 'Profile & Settings',
                icon: CircleAvatar(
                  radius: 17,
                  backgroundColor: AppColors.primary,
                  child: Text(
                    staffName.isNotEmpty ? staffName[0].toUpperCase() : 'P',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                onPressed: () => _onItemTapped(context, 5),
              ),
            ),
          ],
        ),
        body: Stack(
          children: [
            Column(
              children: [
                if (activeBell != null && activeBell.isRinging)
                  _buildBellBanner(activeBell, ref),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.viewInsetsOf(context).bottom > 100
                          ? 0
                          : 78,
                    ),
                    child: navigationShell,
                  ),
                ),
              ],
            ),
            if (MediaQuery.viewInsetsOf(context).bottom <= 100)
              Align(
                alignment: Alignment.bottomCenter,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(
                      bottom: 12,
                      left: 16,
                      right: 16,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.darkPillNav,
                        borderRadius: BorderRadius.circular(36),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _RxMobileNavPillItem(
                            icon: Icons.person_add_rounded,
                            label: 'Walk-in',
                            isSelected: navigationShell.currentIndex == 0,
                            onTap: () => _onItemTapped(context, 0),
                          ),
                          _RxMobileNavPillItem(
                            icon: Icons.people_rounded,
                            label: 'Queue',
                            isSelected: navigationShell.currentIndex == 1,
                            onTap: () => _onItemTapped(context, 1),
                          ),
                          _RxMobileNavPillItem(
                            icon: Icons.receipt_long_rounded,
                            label: 'Billing',
                            badgeCount: unseenBills,
                            isSelected: navigationShell.currentIndex == 2,
                            onTap: () => _onItemTapped(context, 2),
                          ),
                          _RxMobileNavPillItem(
                            icon: Icons.medical_services_rounded,
                            label: 'OT',
                            badgeCount: surgeriesNeedingDate,
                            isSelected: navigationShell.currentIndex == 3,
                            onTap: () => _onItemTapped(context, 3),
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

    // ── Tablet Layout (600 - 1023px) ────────────────────────────────────────
    if (isTablet) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0.5,
          title: Row(
            children: [
              const AppLogo(size: 32),
              const SizedBox(width: 10),
              Text('ILAR Clinic Reception', style: AppTextStyles.titleMedium),
            ],
          ),
          actions: [
            Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.notifications_none_rounded, color: Color(0xFF034DA2)),
                  tooltip: 'Notifications',
                  onPressed: () => _onItemTapped(context, 4),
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
              tooltip: 'Log Out',
              icon: const Icon(
                Icons.logout_rounded,
                color: Color(0xFFDC2626),
                size: 20,
              ),
              onPressed: () => _confirmLogout(context, ref),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: IconButton(
                tooltip: 'Profile & Settings',
                icon: CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.primary,
                  child: Text(
                    staffName.isNotEmpty ? staffName[0].toUpperCase() : 'P',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
                onPressed: () => _onItemTapped(context, 5),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            if (activeBell != null && activeBell.isRinging) _buildBellBanner(activeBell, ref),
            Expanded(
              child: Row(
                children: [
                  NavigationRail(
                    selectedIndex: navigationShell.currentIndex.clamp(0, 4),
                    onDestinationSelected: (idx) => _onItemTapped(context, idx),
                    labelType: NavigationRailLabelType.all,
                    backgroundColor: Colors.white,
                    indicatorColor: AppColors.surface,
                    destinations: [
                      const NavigationRailDestination(
                        icon: Icon(Icons.person_add_outlined),
                        selectedIcon: Icon(Icons.person_add_rounded, color: AppColors.primary),
                        label: Text('New Patient'),
                      ),
                      const NavigationRailDestination(
                        icon: Icon(Icons.people_outline_rounded),
                        selectedIcon: Icon(Icons.people_rounded, color: AppColors.primary),
                        label: Text('Queue'),
                      ),
                      NavigationRailDestination(
                        icon: Badge(
                          isLabelVisible: unseenBills > 0,
                          label: Text('$unseenBills'),
                          child: const Icon(Icons.receipt_long_outlined),
                        ),
                        selectedIcon: Badge(
                          isLabelVisible: unseenBills > 0,
                          label: Text('$unseenBills'),
                          child: const Icon(Icons.receipt_long_rounded, color: AppColors.primary),
                        ),
                        label: const Text('Billing'),
                      ),
                      NavigationRailDestination(
                        icon: Badge(
                          isLabelVisible: surgeriesNeedingDate > 0,
                          label: Text('$surgeriesNeedingDate'),
                          child: const Icon(Icons.medical_services_outlined),
                        ),
                        selectedIcon: Badge(
                          isLabelVisible: surgeriesNeedingDate > 0,
                          label: Text('$surgeriesNeedingDate'),
                          child: const Icon(Icons.medical_services_rounded, color: AppColors.primary),
                        ),
                        label: const Text('Surgeries'),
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
                              child: const Icon(Icons.notifications_rounded, color: AppColors.primary),
                            );
                          },
                        ),
                        label: const Text('Alerts'),
                      ),
                    ],
                  ),
                  const VerticalDivider(thickness: 1, width: 1, color: AppColors.cardBorder),
                  Expanded(child: navigationShell),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // ── Desktop Layout (>= 1024px) ──────────────────────────────────────────
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FA),
      body: Row(
        children: [
          Container(
            width: 240,
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                right: BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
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
                              'Reception',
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

                // Quick Doctor Scope Switcher on Desktop
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _showDoctorSwitcherSheet(context, ref),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.medical_services_outlined,
                            size: 15,
                            color: Color(0xFF034DA2),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              activeScope.displayLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF034DA2),
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.swap_horiz_rounded,
                            size: 16,
                            color: Color(0xFF034DA2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const Divider(height: 1, color: Color(0xFFE2E8F0)),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      _SidebarNavItem(
                        icon: Icons.person_add_outlined,
                        label: 'New patient',
                        isSelected: navigationShell.currentIndex == 0,
                        onTap: () => _onItemTapped(context, 0),
                      ),
                      _SidebarNavItem(
                        icon: Icons.people_outline_rounded,
                        label: 'Queue',
                        isSelected: navigationShell.currentIndex == 1,
                        onTap: () => _onItemTapped(context, 1),
                      ),
                      _SidebarNavItem(
                        icon: Icons.receipt_long_outlined,
                        label: 'Billing',
                        badgeCount: unseenBills,
                        isSelected: navigationShell.currentIndex == 2,
                        onTap: () => _onItemTapped(context, 2),
                      ),
                      _SidebarNavItem(
                        icon: Icons.medical_services_outlined,
                        label: 'Surgeries',
                        badgeCount: surgeriesNeedingDate,
                        isSelected: navigationShell.currentIndex == 3,
                        onTap: () => _onItemTapped(context, 3),
                      ),
                      Consumer(
                        builder: (context, ref, child) {
                          final count = ref.watch(unreadNotificationsCountProvider);
                          return _SidebarNavItem(
                            icon: Icons.notifications_none_rounded,
                            label: 'Notifications',
                            badgeCount: count,
                            isSelected: navigationShell.currentIndex == 4,
                            onTap: () => _onItemTapped(context, 4),
                          );
                        },
                      ),
                      _SidebarNavItem(
                        icon: Icons.wb_sunny_outlined,
                        label: 'Profile',
                        isSelected: navigationShell.currentIndex == 5,
                        onTap: () => _onItemTapped(context, 5),
                      ),
                    ],
                  ),
                ),

                // Quick Doctor Scope Switcher on Desktop
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _showDoctorSwitcherSheet(context, ref),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFBFDBFE)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.medical_services_outlined,
                            size: 15,
                            color: Color(0xFF034DA2),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              activeScope.displayLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF034DA2),
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.swap_horiz_rounded,
                            size: 16,
                            color: Color(0xFF034DA2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const Divider(height: 1, color: Color(0xFFE2E8F0)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  child: InkWell(
                    onTap: () => _onItemTapped(context, 5),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: const Color(0xFF034DA2),
                            child: Text(
                              staffName.isNotEmpty ? staffName[0].toUpperCase() : 'P',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  staffName,
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: const Color(0xFF0F172A),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  'Receptionist',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: const Color(0xFF64748B),
                                  ),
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
          Expanded(
            child: Column(
              children: [
                if (activeBell != null && activeBell.isRinging) _buildBellBanner(activeBell, ref),
                Expanded(
                  child: Container(
                    color: const Color(0xFFF6F8FA),
                    child: navigationShell,
                  ),
                ),
              ],
            ),
          ),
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
          'Are you sure you want to end your receptionist session and return to the login screen?',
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
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(sessionProvider.notifier).signOut();
              if (!context.mounted) return;
              context.go('/');
            },
          ),
        ],
      ),
    );
  }

  void _showDoctorSwitcherSheet(BuildContext context, WidgetRef ref) {
    final doctors = ref.read(liveDoctorsProvider);
    final activeId = ref.read(receptionistDoctorScopeProvider).doctorId;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Switch Active Doctor',
                style: GoogleFonts.inter(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Filters Queue, Billing, Surgeries & New Patient to the selected doctor.',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 14),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFEFF6FF),
                  child: Icon(Icons.groups_rounded, color: AppColors.primary),
                ),
                title: Text(
                  'All Doctors',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w700),
                ),
                trailing: activeId == null
                    ? const Icon(Icons.check_circle_rounded,
                        color: AppColors.primary)
                    : null,
                onTap: () {
                  ref
                      .read(receptionistDoctorScopeProvider.notifier)
                      .selectDoctor(doctorId: null, doctorName: null);
                  Navigator.of(ctx).pop();
                },
              ),
              ...doctors.map(
                (doc) => ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFEFF6FF),
                    child: Text(
                      doc.initials,
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  title: Text(
                    doc.name,
                    style: GoogleFonts.inter(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    doc.specialty,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(fontSize: 12),
                  ),
                  trailing: activeId == doc.id
                      ? const Icon(Icons.check_circle_rounded,
                          color: AppColors.primary)
                      : null,
                  onTap: () {
                    ref
                        .read(receptionistDoctorScopeProvider.notifier)
                        .selectDoctor(doctorId: doc.id, doctorName: doc.name);
                    Navigator.of(ctx).pop();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBellBanner(BellCallRx activeBell, WidgetRef ref) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: Color(0xFFDC2626),
        boxShadow: [
          BoxShadow(
            color: Color(0x33DC2626),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.notifications_active, color: Colors.white, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'CALL BELL: ${activeBell.doctorName} is calling the reception desk!',
              style: GoogleFonts.inter(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFFDC2626),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
            ),
            onPressed: () {
              ref.read(bellCallsRepositoryProvider).acknowledgeCall(activeBell.id);
            },
            child: const Text('Acknowledge', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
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
                  color: isSelected ? const Color(0xFF034DA2) : const Color(0xFF64748B),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected ? const Color(0xFF034DA2) : const Color(0xFF334155),
                    ),
                  ),
                ),
                if (badgeCount > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.error,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$badgeCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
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

class _RxMobileNavPillItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final int badgeCount;
  final VoidCallback onTap;

  const _RxMobileNavPillItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    this.badgeCount = 0,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(
          horizontal: isSelected ? 14 : 12,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? Colors.white.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: isSelected
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.65),
                ),
                if (badgeCount > 0)
                  Positioned(
                    top: -5,
                    right: -7,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.error,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badgeCount > 9 ? '9+' : '$badgeCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (isSelected) ...[
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

