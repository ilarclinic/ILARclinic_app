import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/providers/session_provider.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/services/account_deletion_service.dart';
import '../../../core/services/message_central_otp_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../backend/auth_service.dart';

/// Screen explaining account deletion consequences and processing deletion.
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  bool _confirmed = false;
  bool _isProcessing = false;

  Future<bool> _verifyOtpBeforeDeletion(String phone) async {
    final otpService = MessageCentralOtpService();
    final sendRes = await otpService.sendOtp(rawPhone: phone);
    if (!mounted) return false;
    if (!sendRes.success || (sendRes.verificationId ?? '').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            sendRes.errorMessage ??
                'Could not send verification OTP. Please try again.',
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return false;
    }

    String currentVerifId = sendRes.verificationId!;
    final otpCtrl = TextEditingController();
    String? inlineError;
    bool isVerifying = false;

    final verified = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: Text(
              'Confirm with OTP',
              style: GoogleFonts.inter(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Enter the 6-digit OTP sent to $phone to confirm account deletion.',
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 13,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: otpCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: InputDecoration(
                    labelText: '6-digit OTP',
                    counterText: '',
                    errorText: inlineError,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: isVerifying
                        ? null
                        : () async {
                            final resend =
                                await otpService.sendOtp(rawPhone: phone);
                            if (resend.success &&
                                (resend.verificationId ?? '').isNotEmpty) {
                              currentVerifId = resend.verificationId!;
                              setDialogState(() => inlineError = null);
                            }
                          },
                    child: const Text('Resend OTP'),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed:
                    isVerifying ? null : () => Navigator.of(dialogCtx).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: Colors.white,
                ),
                onPressed: isVerifying
                    ? null
                    : () async {
                        final code = otpCtrl.text.trim();
                        if (code.length < 4) {
                          setDialogState(
                            () => inlineError = 'Enter valid OTP',
                          );
                          return;
                        }
                        setDialogState(() {
                          isVerifying = true;
                          inlineError = null;
                        });
                        final res = await otpService.verifyOtp(
                          verificationId: currentVerifId,
                          otp: code,
                          rawPhone: phone,
                        );
                        if (!dialogCtx.mounted) return;
                        if (res.success) {
                          Navigator.of(dialogCtx).pop(true);
                        } else {
                          setDialogState(() {
                            isVerifying = false;
                            inlineError =
                                res.errorMessage ?? 'Invalid OTP. Try again.';
                          });
                        }
                      },
                child: isVerifying
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Verify & Delete'),
              ),
            ],
          );
        },
      ),
    );
    otpCtrl.dispose();
    return verified == true;
  }

  void _onDeleteAccount() async {
    setState(() => _isProcessing = true);
    final session = ref.read(sessionProvider);
    if (session.phone.trim().isNotEmpty) {
      final ok = await _verifyOtpBeforeDeletion(session.phone);
      if (!ok) {
        if (mounted) setState(() => _isProcessing = false);
        return;
      }
    }
    final scheduledAt = await AccountDeletionService().scheduleAccountDeletion(
      phone: session.phone,
      uid: session.uid.isNotEmpty ? session.uid : AuthService().currentUid,
    );
    await ref.read(sessionProvider.notifier).signOut();
    ref.read(userProvider.notifier).reset();
    await AuthService().signOut();
    if (!mounted) return;

    final dateLabel = DateFormat('d MMM yyyy').format(scheduledAt);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Deletion scheduled for $dateLabel. Log in within 30 days to restore your account.',
        ),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );

    context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          color: AppColors.textDark,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text('Delete Account', style: AppTextStyles.titleMedium),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(
                          color: Color(0xFFFEE2E2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.warning_amber_rounded,
                            color: AppColors.error, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Schedule Account Deletion (30 Days)',
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'What will be removed:',
                    style: AppTextStyles.titleSmall.copyWith(fontSize: 13.5),
                  ),
                  const SizedBox(height: 6),
                  _buildBullet('Your mobile login credentials and patient portal profile.'),
                  _buildBullet(
                    '30-day recovery window: log back in within 30 days to restore your account before permanent deletion.',
                  ),
                  _buildBullet('Active notifications, FCM tokens, and booking reminders.'),
                  const SizedBox(height: 14),
                  Divider(height: 1, color: AppColors.divider),
                  const SizedBox(height: 14),
                  Text(
                    'What will be retained:',
                    style: AppTextStyles.titleSmall.copyWith(fontSize: 13.5),
                  ),
                  const SizedBox(height: 6),
                  _buildBullet(
                    'Statutory clinical consultation charts as required by medical compliance laws.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppColors.cardBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: CheckboxListTile(
                value: _confirmed,
                activeColor: AppColors.error,
                onChanged: (val) => setState(() => _confirmed = val ?? false),
                title: Text(
                  'I understand my account will be deactivated now and permanently deleted after 30 days unless restored.',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _confirmed && !_isProcessing ? _onDeleteAccount : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                disabledBackgroundColor: AppColors.error.withValues(alpha: 0.3),
                minimumSize: const Size.fromHeight(50),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isProcessing
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : Text(
                      'Schedule Account Deletion (30 Days)',
                      style: GoogleFonts.inter(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBullet(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('• ', style: TextStyle(fontWeight: FontWeight.bold)),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.caption.copyWith(
                fontSize: 12.5,
                color: AppColors.textDark.withValues(alpha: 0.8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
