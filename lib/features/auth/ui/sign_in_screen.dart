import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/session_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/phone_validator.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/consent_checkbox.dart';
import '../../../shared/widgets/lottie_loader.dart';
import '../../../shared/widgets/phone_text_field.dart';
import '../../../shared/widgets/primary_button.dart';
import '../controllers/sign_in_controller.dart';
import 'otp_screen.dart';

/// Sign In screen — entry point for phone-number authentication.
///
/// Layout: top section (scrollable) holds logo, heading, phone field,
/// Get OTP button, and consent checkboxes.
/// Bottom section (pinned, non-scrollable) holds the decorative Lottie.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen>
    with SingleTickerProviderStateMixin {
  final _phoneController = TextEditingController();
  final _controller = SignInController();

  late final AnimationController _shakeCtrl;
  late final Animation<double> _shakeAnim;

  bool _consentAge = false;
  bool _consentHealth = false;
  bool _consentReminders = false;
  bool _isLoading = false;
  String? _phoneError;
  String? _consentError;

  @override
  void initState() {
    super.initState();
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _shakeAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -8.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -8.0, end: 8.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 8.0, end: -6.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -6.0, end: 6.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 6.0, end: 0.0), weight: 1),
    ]).animate(_shakeCtrl);

    // Rebuild on every keystroke so validation re-evaluates in real time.
    _phoneController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _shakeCtrl.dispose();
    _phoneController.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onGetOtpPressed() {
    final error = PhoneValidator.validate(_phoneController.text);
    if (error != null) {
      setState(() => _phoneError = error);
      return;
    }

    final cleanDigits = _phoneController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final isStaffOrDoctor = SessionNotifier.isStaffOrAdminPhone(cleanDigits);

    if (!isStaffOrDoctor && (!_consentAge || !_consentHealth)) {
      setState(() {
        _consentError = 'Please agree to the required consents to continue';
      });
      _shakeCtrl.forward(from: 0.0);
      return;
    }

    _onGetOtp();
  }

  Future<void> _onGetOtp() async {
    // Run final validation (catches edge-cases the formatter might miss).
    final error = PhoneValidator.validate(_phoneController.text);
    if (error != null) {
      setState(() => _phoneError = error);
      return;
    }

    setState(() {
      _isLoading = true;
      _phoneError = null;
    });

    final sendResult = await _controller.requestOtp(
      phone: _phoneController.text,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (!sendResult.success) {
      setState(() {
        _phoneError =
            sendResult.errorMessage ?? 'Unable to send OTP. Please try again.';
      });
      _shakeCtrl.forward(from: 0.0);
      return;
    }

    // Fade + slide-up transition to OTP screen.
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (context, animation, secondary) =>
            OtpScreen(phone: _phoneController.text),
        transitionDuration: const Duration(milliseconds: 400),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        transitionsBuilder: (context, animation, secondary, child) {
          return FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            child: SlideTransition(
              position:
                  Tween<Offset>(
                    begin: const Offset(0, 0.06),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(parent: animation, curve: Curves.easeOut),
                  ),
              child: child,
            ),
          );
        },
      ),
    );
  }

  bool _isDesktop(BuildContext context) {
    final isDesktopPlatform =
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux;
    return isDesktopPlatform || MediaQuery.sizeOf(context).width >= 800;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      // Keep layout fixed so bottom Lottie stays in place when keyboard opens.
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 44),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Text('Sign in', style: AppTextStyles.headline),
                                const AppLogo(size: 48),
                              ],
                            ),
                            const SizedBox(height: 32),
                            PhoneTextField(
                              controller: _phoneController,
                              errorText: _phoneError,
                              onChanged: (_) =>
                                  setState(() => _phoneError = null),
                            ),
                            const SizedBox(height: 20),
                            PrimaryButton(
                              label: 'Get OTP',
                              onPressed: _isLoading ? null : _onGetOtpPressed,
                              isLoading: _isLoading,
                            ),
                            const SizedBox(height: 20),
                            AnimatedBuilder(
                              animation: _shakeAnim,
                              builder: (_, child) => Transform.translate(
                                offset: Offset(_shakeAnim.value, 0),
                                child: child,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (_consentError != null)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Text(
                                        _consentError!,
                                        style: AppTextStyles.error,
                                      ),
                                    ),
                                  _ConsentSection(
                                    consentAge: _consentAge,
                                    consentHealth: _consentHealth,
                                    consentReminders: _consentReminders,
                                    onAgeChanged: (v) {
                                      setState(() {
                                        _consentAge = v ?? false;
                                        if (_consentAge && _consentHealth) {
                                          _consentError = null;
                                        }
                                      });
                                    },
                                    onHealthChanged: (v) {
                                      setState(() {
                                        _consentHealth = v ?? false;
                                        if (_consentAge && _consentHealth) {
                                          _consentError = null;
                                        }
                                      });
                                    },
                                    onRemindersChanged: (v) => setState(
                                      () => _consentReminders = v ?? false,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                      if (!_isDesktop(context)) ...[
                        const Spacer(),
                        // ── Bottom Lottie pinned to bottom edge (mobile only) ──
                        SizedBox(
                          width: double.infinity,
                          child: LottieLoader(
                            assetPath: 'assets/lottie/signinlottie.json',
                            height: 210,
                            alignment: Alignment.bottomCenter,
                            fit: BoxFit.fitWidth,
                            repeat: true,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Extracted consent section to keep [_SignInScreenState.build] readable.
class _ConsentSection extends StatelessWidget {
  final bool consentAge;
  final bool consentHealth;
  final bool consentReminders;
  final ValueChanged<bool?> onAgeChanged;
  final ValueChanged<bool?> onHealthChanged;
  final ValueChanged<bool?> onRemindersChanged;

  const _ConsentSection({
    required this.consentAge,
    required this.consentHealth,
    required this.consentReminders,
    required this.onAgeChanged,
    required this.onHealthChanged,
    required this.onRemindersChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConsentCheckbox(
          value: consentAge,
          onChanged: onAgeChanged,
          required: true,
          plainText: "I'm 18+ (or a guardian) and accept the Terms and Privacy Policy.",
          links: [
            ConsentLink(
              label: 'Terms',
              onTap: () => context.push('/legal/terms'),
            ),
            ConsentLink(
              label: 'Privacy Policy',
              onTap: () => context.push('/legal/privacy'),
            ),
          ],
        ),
        ConsentCheckbox(
          value: consentHealth,
          onChanged: onHealthChanged,
          required: true,
          plainText: 'I consent to my health data being used for my treatment.',
        ),
        ConsentCheckbox(
          value: consentReminders,
          onChanged: onRemindersChanged,
          required: false,
          plainText: 'Send me appointment reminders.',
        ),
      ],
    );
  }
}
