import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/session_provider.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/profile_validators.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/dob_picker_sheet.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/profile_avatar.dart';
import '../../../core/services/clinic_notification_service.dart';
import '../controllers/create_profile_controller.dart';

/// Screen displayed right after OTP verification to create patient profile.
class CreateProfileScreen extends ConsumerStatefulWidget {
  const CreateProfileScreen({super.key});

  @override
  ConsumerState<CreateProfileScreen> createState() => _CreateProfileScreenState();
}

class _CreateProfileScreenState extends ConsumerState<CreateProfileScreen>
    with SingleTickerProviderStateMixin {

  // ── Controllers ─────────────────────────────────────────────────────────────
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _guardianNameController = TextEditingController();
  final _profileController = CreateProfileController();
  final _scrollController = ScrollController();

  // ── State variables ─────────────────────────────────────────────────────────
  DateTime? _selectedDob;
  String? _selectedGender;
  bool _isFamilyMember = false;
  String? _selectedRelationship;
  bool _isLoading = false;

  // ── Error state ─────────────────────────────────────────────────────────────
  String? _fullNameError;
  String? _dobError;
  String? _genderError;
  String? _emailError;
  String? _guardianNameError;
  String? _relationshipError;

  // ── Shake animation ─────────────────────────────────────────────────────────
  late final AnimationController _shakeCtrl;
  late final Animation<double> _shakeAnim;

  // ── Focus Nodes ─────────────────────────────────────────────────────────────
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _emailFocus = FocusNode();
  final FocusNode _guardianFocus = FocusNode();

  static const List<String> _genders = ['Male', 'Female', 'Other'];
  static const List<String> _relationships = [
    'Mother',
    'Father',
    'Spouse',
    'Son/Daughter',
    'Sibling',
    'Other',
  ];

  static const List<String> _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  @override
  void initState() {
    super.initState();
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _shakeAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -8.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -8.0, end: 8.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 8.0, end: -6.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -6.0, end: 6.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 6.0, end: 0.0), weight: 1),
    ]).animate(_shakeCtrl);

    // Listen to full name to update avatar initials in real time
    _fullNameController.addListener(() => setState(() {}));

    // Trigger validation when user finishes editing a field
    _nameFocus.addListener(() {
      if (!_nameFocus.hasFocus && _fullNameController.text.trim().isNotEmpty) {
        setState(() {
          _fullNameError = ProfileValidators.validateFullName(
            _fullNameController.text,
          );
        });
      }
    });

    _emailFocus.addListener(() {
      if (!_emailFocus.hasFocus && _emailController.text.trim().isNotEmpty) {
        setState(() {
          _emailError = ProfileValidators.validateEmail(
            _emailController.text,
          );
        });
      }
    });

    _guardianFocus.addListener(() {
      if (!_guardianFocus.hasFocus &&
          _isFamilyMember &&
          _guardianNameController.text.trim().isNotEmpty) {
        setState(() {
          _guardianNameError = ProfileValidators.validateGuardianName(
            _guardianNameController.text,
          );
        });
      }
    });
  }

  @override
  void dispose() {
    _shakeCtrl.dispose();
    _fullNameController.dispose();
    _emailController.dispose();
    _guardianNameController.dispose();
    _scrollController.dispose();
    _nameFocus.dispose();
    _emailFocus.dispose();
    _guardianFocus.dispose();
    super.dispose();
  }

  // ── Form Validation & Submission ───────────────────────────────────────────

  void _onContinuePressed() {
    // Reset errors
    setState(() {
      _fullNameError = ProfileValidators.validateFullName(
        _fullNameController.text,
      );
      _dobError = _selectedDob == null
          ? 'Please select your date of birth'
          : null;
      _genderError = _selectedGender == null
          ? 'Please select your gender'
          : null;
      _emailError = ProfileValidators.validateEmail(_emailController.text);

      if (_isFamilyMember) {
        _guardianNameError = ProfileValidators.validateGuardianName(
          _guardianNameController.text,
        );
        _relationshipError = _selectedRelationship == null
            ? 'Please select your relationship'
            : null;
      } else {
        _guardianNameError = null;
        _relationshipError = null;
      }
    });

    final hasError =
        _fullNameError != null ||
        _dobError != null ||
        _genderError != null ||
        _emailError != null ||
        _guardianNameError != null ||
        _relationshipError != null;

    if (hasError) {
      _shakeCtrl.forward(from: 0.0);
      // Auto-scroll to top if first fields have error
      if (_fullNameError != null || _dobError != null || _genderError != null) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
      return;
    }

    _submitProfile();
  }

  Future<void> _submitProfile() async {
    setState(() => _isLoading = true);

    final data = ProfileData(
      fullName: _fullNameController.text.trim(),
      dob: _selectedDob!,
      gender: _selectedGender!,
      email: _emailController.text.trim().isEmpty
          ? null
          : _emailController.text.trim(),
      isFamilyMember: _isFamilyMember,
      guardianName: _isFamilyMember
          ? _guardianNameController.text.trim()
          : null,
      relationship: _isFamilyMember ? _selectedRelationship : null,
    );

    final session = ref.read(sessionProvider);
    await _profileController.saveProfile(
      data: data,
      phone: session.phone,
    );

    // Notify receptionist about new online patient registration
    try {
      await ClinicNotificationService.onNewPatientRegisteredOnline(
        patientName: data.fullName,
        patientPhone: session.phone,
      );
    } catch (_) {}

    ref.read(userProvider.notifier).updateFromAuth(
          fullName: data.fullName,
          dob: data.dob,
          gender: data.gender,
          email: data.email,
          isFamilyMember: data.isFamilyMember,
          guardianName: data.guardianName,
          relationship: data.relationship,
        );

    ref.read(sessionProvider.notifier).signIn(
          rawPhone: session.phone,
          uid: session.uid,
          name: data.fullName,
          hasCompletedProfile: true,
        );

    if (!mounted) return;
    setState(() => _isLoading = false);

    context.go('/home');
  }


  // ── DOB Picker invocation ──────────────────────────────────────────────────

  Future<void> _openDobPicker() async {
    FocusScope.of(context).unfocus();
    final pickedDate = await DobPickerSheet.show(
      context,
      initialDate: _selectedDob,
    );

    if (pickedDate != null && mounted) {
      setState(() {
        _selectedDob = pickedDate;
        _dobError = null;
      });
    }
  }

  String _formatDob(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')} ${_monthNames[date.month - 1]} ${date.year}';
  }

  // ── Build Method ───────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // PopScope ensures user cannot go back to OTP screen
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: AnimatedBuilder(
            animation: _shakeAnim,
            builder: (context, child) => Transform.translate(
              offset: Offset(_shakeAnim.value, 0),
              child: child,
            ),
            child: SingleChildScrollView(
              controller: _scrollController,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 36),

                  // Heading + Clinic Logo
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Create your profile',
                            style: AppTextStyles.headline,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tell us a bit about you',
                            style: AppTextStyles.muted,
                          ),
                        ],
                      ),
                      const AppLogo(size: 48),
                    ],
                  ),
                  const SizedBox(height: 28),

                  // Patient Avatar with Live Initials
                  ProfileAvatar(name: _fullNameController.text),
                  const SizedBox(height: 28),

                  // ── Full Name Field ─────────────────────────────────────────
                  _buildLabel('Full name', isRequired: true),
                  const SizedBox(height: 6),
                  _buildDecoratedInput(
                    controller: _fullNameController,
                    focusNode: _nameFocus,
                    hintText: 'Enter your full name',
                    icon: Icons.person_outline_rounded,
                    inputFormatters: [NameInputFormatter()],
                    textCapitalization: TextCapitalization.words,
                    errorText: _fullNameError,
                    onChanged: (val) {
                      if (_fullNameError != null) {
                        setState(() {
                          _fullNameError = ProfileValidators.validateFullName(val);
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 18),

                  // ── Date of Birth Field ─────────────────────────────────────
                  _buildLabel('Date of birth', isRequired: true),
                  const SizedBox(height: 6),
                  _buildDobSelector(),
                  const SizedBox(height: 18),

                  // ── Gender Selection ────────────────────────────────────────
                  _buildLabel('Gender', isRequired: true),
                  const SizedBox(height: 8),
                  _buildGenderChips(),
                  if (_genderError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 4),
                      child: Text(_genderError!, style: AppTextStyles.error),
                    ),
                  const SizedBox(height: 18),

                  // ── Email Field (Optional) ──────────────────────────────────
                  _buildLabel('Email', isRequired: false),
                  const SizedBox(height: 6),
                  _buildDecoratedInput(
                    controller: _emailController,
                    focusNode: _emailFocus,
                    hintText: 'Enter your email address',
                    icon: Icons.mail_outline_rounded,
                    keyboardType: TextInputType.emailAddress,
                    inputFormatters: [EmailInputFormatter()],
                    errorText: _emailError,
                    onChanged: (val) {
                      if (_emailError != null) {
                        setState(() {
                          _emailError = ProfileValidators.validateEmail(val);
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 22),

                  // ── Divider ─────────────────────────────────────────────────
                  Divider(
                    color: AppColors.surface.withValues(alpha: 0.9),
                    thickness: 1.5,
                  ),
                  const SizedBox(height: 12),

                  // ── Family Member Toggle ────────────────────────────────────
                  _buildFamilyMemberToggle(),
                  const SizedBox(height: 8),

                  // ── Guardian Section (Animated Expand) ──────────────────────
                  AnimatedSize(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                    child: _isFamilyMember
                        ? _buildGuardianSection()
                        : const SizedBox.shrink(),
                  ),

                  const SizedBox(height: 28),

                  // ── Continue CTA Button ─────────────────────────────────────
                  PrimaryButton(
                    label: 'Continue',
                    onPressed: _isLoading ? null : _onContinuePressed,
                    isLoading: _isLoading,
                  ),
                  const SizedBox(height: 36),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Helper Widgets ─────────────────────────────────────────────────────────

  Widget _buildLabel(String text, {required bool isRequired}) {
    return Row(
      children: [
        Text(
          text,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.textDark,
          ),
        ),
        if (isRequired) ...[
          const SizedBox(width: 3),
          Text(
            '*',
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.error,
            ),
          ),
        ] else ...[
          const SizedBox(width: 4),
          Text(
            '(optional)',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDecoratedInput({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String hintText,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization textCapitalization = TextCapitalization.none,
    List<TextInputFormatter>? inputFormatters,
    String? errorText,
    ValueChanged<String>? onChanged,
  }) {
    final hasError = errorText != null;
    final isFocused = focusNode.hasFocus;

    final borderColor = hasError
        ? AppColors.error
        : (isFocused ? AppColors.primary : AppColors.surface);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Focus(
          focusNode: focusNode,
          onFocusChange: (_) => setState(() {}),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor, width: 1.5),
            ),
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Icon(
                    icon,
                    size: 20,
                    color: isFocused ? AppColors.primary : AppColors.secondary,
                  ),
                ),
                Container(
                  width: 1.2,
                  height: 22,
                  color: AppColors.primary.withValues(alpha: 0.18),
                ),
                Expanded(
                  child: TextFormField(
                    controller: controller,
                    keyboardType: keyboardType,
                    textCapitalization: textCapitalization,
                    inputFormatters: inputFormatters,
                    style: AppTextStyles.body.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                    onChanged: onChanged,
                    decoration: InputDecoration(
                      hintText: hintText,
                      hintStyle: AppTextStyles.body.copyWith(
                        color: AppColors.textMuted,
                        fontSize: 14,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: hasError
              ? Padding(
                  key: ValueKey(errorText),
                  padding: const EdgeInsets.only(top: 6, left: 4),
                  child: Text(errorText, style: AppTextStyles.error),
                )
              : const SizedBox(key: ValueKey('empty_err'), height: 0),
        ),
      ],
    );
  }

  Widget _buildDobSelector() {
    final hasDate = _selectedDob != null;
    final hasError = _dobError != null;

    final borderColor = hasError
        ? AppColors.error
        : (hasDate ? AppColors.primary : AppColors.surface);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: _openDobPicker,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor, width: 1.5),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_today_rounded,
                  size: 20,
                  color: AppColors.secondary,
                ),
                const SizedBox(width: 14),
                Container(
                  width: 1.2,
                  height: 22,
                  color: AppColors.primary.withValues(alpha: 0.18),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    hasDate
                        ? _formatDob(_selectedDob!)
                        : 'Select date of birth',
                    style: AppTextStyles.body.copyWith(
                      fontSize: 15,
                      fontWeight: hasDate ? FontWeight.w600 : FontWeight.w400,
                      color: hasDate ? AppColors.textDark : AppColors.textMuted,
                    ),
                  ),
                ),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 22,
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: hasError
              ? Padding(
                  key: ValueKey(_dobError),
                  padding: const EdgeInsets.only(top: 6, left: 4),
                  child: Text(_dobError!, style: AppTextStyles.error),
                )
              : const SizedBox(key: ValueKey('empty_dob_err'), height: 0),
        ),
      ],
    );
  }

  Widget _buildGenderChips() {
    return Row(
      children: _genders.map((gender) {
        final isSelected = _selectedGender == gender;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedGender = gender;
                  _genderError = null;
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.primary.withValues(alpha: 0.12),
                    width: 1.4,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (isSelected) ...[
                        const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        gender,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isSelected ? Colors.white : AppColors.textDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildFamilyMemberToggle() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.family_restroom_rounded,
            size: 22,
            color: AppColors.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Registering for a child or family member',
              style: AppTextStyles.body.copyWith(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Switch.adaptive(
            value: _isFamilyMember,
            activeThumbColor: AppColors.primary,
            activeTrackColor: AppColors.primary.withValues(alpha: 0.5),
            onChanged: (val) {
              setState(() {
                _isFamilyMember = val;
                if (!_isFamilyMember) {
                  _guardianNameError = null;
                  _relationshipError = null;
                }
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildGuardianSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 18),
        _buildLabel("Guardian's name", isRequired: true),
        const SizedBox(height: 6),
        _buildDecoratedInput(
          controller: _guardianNameController,
          focusNode: _guardianFocus,
          hintText: "Enter guardian's full name",
          icon: Icons.shield_outlined,
          inputFormatters: [NameInputFormatter()],
          textCapitalization: TextCapitalization.words,
          errorText: _guardianNameError,
          onChanged: (val) {
            if (_guardianNameError != null) {
              setState(() {
                _guardianNameError = ProfileValidators.validateGuardianName(val);
              });
            }
          },
        ),
        const SizedBox(height: 18),
        _buildLabel('Relationship', isRequired: true),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _relationships.map((rel) {
            final isSelected = _selectedRelationship == rel;
            return GestureDetector(
              onTap: () {
                setState(() {
                  _selectedRelationship = rel;
                  _relationshipError = null;
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.secondary : AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.secondary
                        : AppColors.primary.withValues(alpha: 0.12),
                    width: 1.2,
                  ),
                ),
                child: Text(
                  rel,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? Colors.white : AppColors.textDark,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        if (_relationshipError != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(_relationshipError!, style: AppTextStyles.error),
          ),
      ],
    );
  }
}
