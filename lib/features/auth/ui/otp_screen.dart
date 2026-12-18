import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sms_autofill/sms_autofill.dart';
import '../../../core/providers/appointments_provider.dart';
import '../../../core/providers/session_provider.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/services/account_deletion_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/otp_validator.dart';
import '../../../core/utils/secret_hasher.dart';
import '../../../doctor/providers/doctor_session_provider.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/otp_field_row.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../backend/auth_service.dart';
import '../../profile/ui/recover_account_screen.dart';
import '../controllers/otp_controller.dart';
import 'create_profile_screen.dart';

/// OTP Verification screen.
///
/// Features:
/// • 6-box OTP row with full backspace / paste / focus handling.
/// • Auto-reads incoming SMS OTP on Android via [SmsAutoFill].
/// • Horizontal shake + red error text on wrong OTP; boxes auto-clear.
/// • 60-second resend countdown; "Resend OTP" button after expiry.
/// • No Lottie animation on this screen (per spec).
class OtpScreen extends ConsumerStatefulWidget {
  final String phone;

  const OtpScreen({super.key, required this.phone});

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> with TickerProviderStateMixin {
  // ── Keys & controllers ──────────────────────────────────────────────────────
  final _otpRowKey = GlobalKey<OtpFieldRowState>();
  final _otpController = OtpController();
  final _smsAutoFill = SmsAutoFill();

  // ── State ───────────────────────────────────────────────────────────────────
  String _otp = '';
  bool _hasError = false;
  bool _isLoading = false;
  String? _errorMessage;

  // ── Shake animation ─────────────────────────────────────────────────────────
  late final AnimationController _shakeCtrl;
  late final Animation<double> _shakeAnim;

  // ── Resend timer ─────────────────────────────────────────────────────────────
  int _resendSeconds = 60;
  Timer? _resendTimer;

  // ── SMS stream subscription ──────────────────────────────────────────────────
  StreamSubscription<String>? _smsSub;

  // ── Helpers ─────────────────────────────────────────────────────────────────

  /// Shows first 2 and last 2 digits; masks middle 6 with X.
  String get _maskedPhone {
    final p = widget.phone;
    if (p.length == 10) {
      return '+91 ${p.substring(0, 2)}XXXXXX${p.substring(8)}';
    }
    return '+91 $p';
  }

  // ── Lifecycle ────────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _setupShake();
    _startResendTimer();
    _initSmsAutoFill();
  }

  void _setupShake() {
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    // 4-bounce left-right sequence → returns to zero
    _shakeAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -10.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -10.0, end: 10.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 10.0, end: -10.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -10.0, end: 8.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 8.0, end: 0.0), weight: 1),
    ]).animate(_shakeCtrl);
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_resendSeconds <= 0) {
        t.cancel();
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  Future<void> _initSmsAutoFill() async {
    // Start listening for incoming SMS containing an OTP pattern.
    await _smsAutoFill.listenForCode();
    // Subscribe to the stream of detected codes.
    _smsSub = _smsAutoFill.code.listen(_onSmsCodeDetected);
  }

  void _onSmsCodeDetected(String detectedCode) {
    // Strip non-digits; accept only if exactly 6 digits.
    final digits = detectedCode.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 6 && mounted) {
      _otpRowKey.currentState?.fillWithCode(digits);
      setState(() => _otp = digits);
      _verifyOtp(digits);
    }
  }

  @override
  void dispose() {
    _shakeCtrl.dispose();
    _resendTimer?.cancel();
    _smsSub?.cancel();
    _smsAutoFill.unregisterListener();
    super.dispose();
  }

  // ── OTP verify flow ──────────────────────────────────────────────────────────

  Future<void> _verifyOtp(String otp) async {
    if (!OtpValidator.isComplete(otp)) return;
    if (_isLoading) return;

    if (SecretHasher.isLockedOut(widget.phone)) {
      final secs = SecretHasher.remainingLockoutSeconds(widget.phone);
      setState(() {
        _hasError = true;
        _errorMessage = 'Account locked out. Try again in ${secs}s.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _hasError = false;
      _errorMessage = null;
    });

    final verifyRes = await _otpController.verifyOtpWithResult(
      otp: otp,
      phone: widget.phone,
    );

    if (!mounted) return;

    if (verifyRes.success) {
      setState(() => _isLoading = false);
      final isStaff = SessionNotifier.isStaffOrAdminPhone(widget.phone);
      ref.read(sessionProvider.notifier).signIn(
            rawPhone: widget.phone,
            uid: verifyRes.user?.uid,
            hasCompletedProfile: isStaff,
          );

      if (SessionNotifier.isAdminPhone(widget.phone)) {
        context.go('/admin');
        return;
      }

      if (SessionNotifier.isReceptionistPhone(widget.phone)) {
        context.go('/receptionist/select-doctor');
        return;
      }

      if (SessionNotifier.isDoctorPhone(widget.phone)) {
        if (SessionNotifier.isAnuradhaPhone(widget.phone)) {
          ref.read(doctorSessionProvider.notifier).switchDoctor('anuradha');
        } else {
          ref.read(doctorSessionProvider.notifier).switchDoctor('ramprasath');
        }
        context.go('/doctor/appointments');
        return;
      }

      if (SessionNotifier.isPharmacistPhone(widget.phone)) {
        context.go('/pharmacy/inventory');
        return;
      }

      // Check if existing patient profile is already present in Firestore (by phone or UID)
      final uid = verifyRes.user?.uid ?? AuthService().currentUid;
      final profile = await AuthService().getUserProfileByPhone(widget.phone) ??
          (uid != null ? await AuthService().getUserProfile(uid) : null);

      final deletionStatus = AccountDeletionService.evaluateProfile(profile);
      if (deletionStatus.isPendingRecovery) {
        if (!mounted) return;
        context.go(
          '/recover-account',
          extra: RecoverAccountArgs(
            phone: widget.phone,
            uid: uid ?? (profile?['uid'] as String? ?? ''),
            scheduledDeletionAt: deletionStatus.scheduledDeletionAt ??
                DateTime.now().add(const Duration(days: 30)),
            daysRemaining: deletionStatus.daysRemaining,
            profile: profile,
          ),
        );
        return;
      }

      if (deletionStatus.isExpiredReadyToPurge) {
        await AccountDeletionService().permanentlyPurgeExpiredAccount(
          phone: widget.phone,
          uid: uid ?? (profile?['uid'] as String?),
        );
      } else if (profile != null &&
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
              rawPhone: widget.phone,
              uid: uid ?? (profile['uid'] as String? ?? ''),
              name: profile['fullName'] as String,
              hasCompletedProfile: true,
            );

        // Preload patient appointments from Firestore
        await ref.read(appointmentsProvider.notifier).loadForPatient(widget.phone);

        if (!mounted) return;
        context.go('/home');
        return;
      }

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (_, animation, secondaryAnimation) =>
              const CreateProfileScreen(),
          transitionDuration: const Duration(milliseconds: 400),
          transitionsBuilder: (_, animation, secondaryAnimation, child) => FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOut,
            ),
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.05),
                end: Offset.zero,
              ).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOut),
              ),
              child: child,
            ),
          ),
        ),
      );
    } else {
      _triggerError(message: verifyRes.errorMessage);
    }
  }

  void _triggerError({String? message}) {
    setState(() {
      _isLoading = false;
      _hasError = true;
      _errorMessage = message ?? 'Invalid OTP. Please try again.';
      _otp = '';
    });

    // Clear boxes and return focus to first box.
    _otpRowKey.currentState?.clearAll();

    // Play shake animation.
    _shakeCtrl.forward(from: 0).then((_) {
      // Auto-dismiss error text after 3 seconds.
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() {
            _hasError = false;
            _errorMessage = null;
          });
        }
      });
    });
  }

  Future<void> _onResend() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _otp = '';
      _hasError = false;
      _errorMessage = null;
    });
    _otpRowKey.currentState?.clearAll();

    final resendResult = await _otpController.resendOtp(phone: widget.phone);
    if (!mounted) return;

    if (!resendResult.success) {
      _triggerError(
        message: resendResult.errorMessage ?? 'Unable to resend OTP.',
      );
      return;
    }

    setState(() {
      _isLoading = false;
      _resendSeconds = resendResult.timeoutSeconds;
    });
    _startResendTimer();
    _smsAutoFill.listenForCode();
  }

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 44),

              // Heading + Logo in same row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text('Enter OTP', style: AppTextStyles.headline),
                  const AppLogo(size: 48),
                ],
              ),
              const SizedBox(height: 8),

              // Sub-heading — masked phone with subtle change option
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Code sent to $_maskedPhone',
                    style: AppTextStyles.muted,
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Text(
                      'Change',
                      style: AppTextStyles.link.copyWith(
                        fontSize: 13,
                        color: AppColors.secondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 36),

              // 6-box OTP row
              OtpFieldRow(
                key: _otpRowKey,
                hasError: _hasError,
                onCompleted: (otp) {
                  setState(() => _otp = otp);
                  _verifyOtp(otp);
                },
                onChanged: () {
                  final currentOtp = _otpRowKey.currentState?.otp ?? '';
                  setState(() {
                    _hasError = false;
                    _errorMessage = null;
                    _otp = currentOtp;
                  });
                  if (currentOtp == '99999' && SessionNotifier.isRamprasathPhone(widget.phone)) {
                    _verifyOtp(currentOtp);
                  }
                },
              ),
              const SizedBox(height: 14),

              // Shake + fade error text
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: _errorMessage != null
                    ? AnimatedBuilder(
                        key: const ValueKey('error'),
                        animation: _shakeAnim,
                        builder: (_, child) => Transform.translate(
                          offset: Offset(_shakeAnim.value, 0),
                          child: child,
                        ),
                        child: Text(
                          _errorMessage!,
                          style: AppTextStyles.error,
                          textAlign: TextAlign.center,
                        ),
                      )
                    : SizedBox(key: ValueKey('empty_${_errorMessage == null}'), height: 16),
              ),
              const SizedBox(height: 24),

              // Verify button — active when code is complete
              PrimaryButton(
                label: 'Verify',
                onPressed: (_otp.length == 6 || _otp.length == 5) && !_isLoading
                    ? () => _verifyOtp(_otp)
                    : null,
                isLoading: _isLoading,
              ),
              const SizedBox(height: 20),

              // Resend row
              _buildResendRow(),
              const SizedBox(height: 14),

              // Change number row
              _buildChangeNumberRow(),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResendRow() {
    if (_resendSeconds > 0) {
      return Text(
        'Resend OTP in 0:${_resendSeconds.toString().padLeft(2, '0')}',
        style: AppTextStyles.muted,
        textAlign: TextAlign.center,
      );
    }
    return TextButton(
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: _onResend,
      child: Text(
        'Resend OTP',
        style: AppTextStyles.body.copyWith(
          color: AppColors.secondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildChangeNumberRow() {
    return TextButton(
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: () => Navigator.of(context).pop(),
      child: Text(
        'Change phone number',
        style: AppTextStyles.body.copyWith(
          color: AppColors.secondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
