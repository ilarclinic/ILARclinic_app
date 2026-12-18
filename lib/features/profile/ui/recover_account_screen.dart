import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/appointments_provider.dart';
import '../../../core/providers/session_provider.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/services/account_deletion_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../backend/auth_service.dart';

class RecoverAccountArgs {
  final String phone;
  final String uid;
  final DateTime scheduledDeletionAt;
  final int daysRemaining;
  final Map<String, dynamic>? profile;

  const RecoverAccountArgs({
    required this.phone,
    required this.uid,
    required this.scheduledDeletionAt,
    required this.daysRemaining,
    this.profile,
  });
}

/// Shown when a patient logs in during their 30-day scheduled deletion window.
class RecoverAccountScreen extends ConsumerStatefulWidget {
  final RecoverAccountArgs args;

  const RecoverAccountScreen({
    super.key,
    required this.args,
  });

  @override
  ConsumerState<RecoverAccountScreen> createState() =>
      _RecoverAccountScreenState();
}

class _RecoverAccountScreenState extends ConsumerState<RecoverAccountScreen> {
  bool _isRestoring = false;

  Future<void> _restoreAccount() async {
    setState(() => _isRestoring = true);
    await AccountDeletionService().restoreAccount(
      phone: widget.args.phone,
      uid: widget.args.uid,
    );

    final profile = widget.args.profile;
    if (profile != null &&
        profile['fullName'] != null &&
        (profile['fullName'] as String).trim().isNotEmpty) {
      final dobStr = profile['dob'] as String?;
      final dob = dobStr != null
          ? DateTime.tryParse(dobStr) ?? DateTime(2000, 1, 1)
          : DateTime(2000, 1, 1);
      ref.read(userProvider.notifier).updateFromAuth(
            fullName: profile['fullName'] as String,
            dob: dob,
            gender: (profile['gender'] as String?) ?? 'Other',
            email: profile['email'] as String?,
            isFamilyMember: profile['isFamilyMember'] as bool? ?? false,
            guardianName: profile['guardianName'] as String?,
            relationship: profile['relationship'] as String?,
          );
      ref.read(sessionProvider.notifier).signIn(
            rawPhone: widget.args.phone,
            uid: widget.args.uid,
            name: profile['fullName'] as String,
            hasCompletedProfile: true,
          );
    }

    await ref
        .read(appointmentsProvider.notifier)
        .loadForPatient(widget.args.phone);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Welcome back! Your account deletion was cancelled.'),
        backgroundColor: Color(0xFF15803D),
        behavior: SnackBarBehavior.floating,
      ),
    );
    context.go('/home');
  }

  Future<void> _continueDeletionAndLogOut() async {
    await ref.read(sessionProvider.notifier).signOut();
    ref.read(userProvider.notifier).reset();
    await AuthService().signOut();
    if (!mounted) return;
    context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final dateStr =
        DateFormat('d MMM yyyy').format(widget.args.scheduledDeletionAt);
    final days = widget.args.daysRemaining;

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFEF3C7),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.restore_rounded,
                        size: 32,
                        color: Color(0xFFB45309),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Your Account Is Scheduled for Deletion',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '$days ${days == 1 ? 'day' : 'days'} remaining · Scheduled $dateStr',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF92400E),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'You requested to delete your ILAR Clinic portal account. If you want to keep your profile, appointments, prescriptions, and bills, restore your account now.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body.copyWith(
                        fontSize: 13.5,
                        color: AppColors.textMuted,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _isRestoring ? null : _restoreAccount,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(50),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _isRestoring
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              'Keep & Restore Account',
                              style: GoogleFonts.inter(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed:
                          _isRestoring ? null : _continueDeletionAndLogOut,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.error,
                        minimumSize: const Size.fromHeight(44),
                      ),
                      child: Text(
                        'Continue Deletion & Log Out',
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
