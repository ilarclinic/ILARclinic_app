import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/providers/session_provider.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/dob_picker_sheet.dart';
import '../../../shared/widgets/primary_button.dart';

/// Screen allowing patient to update their clinical personal details.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _bloodGroupCtrl;
  late final TextEditingController _allergiesCtrl;
  late final TextEditingController _emergencyCtrl;
  late final TextEditingController _cityCtrl;

  late DateTime _dob;
  late String _gender;
  bool _isLoading = false;

  static const List<String> _genders = ['Male', 'Female', 'Other'];

  @override
  void initState() {
    super.initState();
    final user = ref.read(userProvider);
    _nameCtrl = TextEditingController(text: user.fullName);
    _emailCtrl = TextEditingController(text: user.email ?? '');
    _bloodGroupCtrl = TextEditingController(text: user.bloodGroup);
    _allergiesCtrl = TextEditingController(text: user.allergies);
    _emergencyCtrl = TextEditingController(text: user.emergencyContact);
    _cityCtrl = TextEditingController(text: user.city);
    _dob = user.dob;
    _gender = user.gender;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _bloodGroupCtrl.dispose();
    _allergiesCtrl.dispose();
    _emergencyCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  Future<void> _openDobPicker() async {
    final picked = await DobPickerSheet.show(context, initialDate: _dob);
    if (picked != null && mounted) {
      setState(() => _dob = picked);
    }
  }

  Future<void> _saveChanges() async {
    if (_nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your full name')),
      );
      return;
    }

    setState(() => _isLoading = true);
    await Future.delayed(const Duration(milliseconds: 700));

    final current = ref.read(userProvider);
    final sessionPhone = ref.read(sessionProvider).phone;
    final resolvedPhone =
        current.phone.trim().isNotEmpty ? current.phone : sessionPhone;
    final updated = current.copyWith(
      phone: resolvedPhone,
      fullName: _nameCtrl.text.trim(),
      email: _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
      bloodGroup: _bloodGroupCtrl.text.trim(),
      allergies: _allergiesCtrl.text.trim(),
      emergencyContact: _emergencyCtrl.text.trim(),
      city: _cityCtrl.text.trim(),
      dob: _dob,
      gender: _gender,
    );

    ref.read(userProvider.notifier).updateProfile(updated);

    if (!mounted) return;
    setState(() => _isLoading = false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Profile updated successfully!'),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final session = ref.watch(sessionProvider);
    final displayPhone =
        user.phone.trim().isNotEmpty ? user.phone : session.phone;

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
          'Edit Profile',
          style: AppTextStyles.titleMedium.copyWith(color: context.textPrimary),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Read-only Phone Field ───────────────────────────────────────
            _buildFieldLabel('Phone Number (Verified)'),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFE9EDF5),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.lock_outline_rounded,
                      size: 18, color: AppColors.textMuted),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      displayPhone.isNotEmpty ? displayPhone : 'Not available',
                      style: AppTextStyles.body.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  Text(
                    'Read-only',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // ── Full Name ───────────────────────────────────────────────────
            _buildFieldLabel('Full Name', isRequired: true),
            const SizedBox(height: 6),
            _buildTextInput(
              controller: _nameCtrl,
              icon: Icons.person_outline_rounded,
              hint: 'Full name',
            ),
            const SizedBox(height: 18),

            // ── Date of Birth ───────────────────────────────────────────────
            _buildFieldLabel('Date of Birth', isRequired: true),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: _openDobPicker,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today_rounded,
                        size: 18, color: AppColors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        DateFormat('d MMMM yyyy').format(_dob),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Icon(Icons.arrow_drop_down, color: AppColors.textMuted),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // ── Gender ──────────────────────────────────────────────────────
            _buildFieldLabel('Gender', isRequired: true),
            const SizedBox(height: 8),
            Row(
              children: _genders.map((g) {
                final isSelected = _gender == g;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: GestureDetector(
                      onTap: () => setState(() => _gender = g),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: isSelected ? AppColors.primary : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.cardBorder,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          g,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color:
                                isSelected ? Colors.white : AppColors.textDark,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),

            // ── Email ───────────────────────────────────────────────────────
            _buildFieldLabel('Email Address'),
            const SizedBox(height: 6),
            _buildTextInput(
              controller: _emailCtrl,
              icon: Icons.mail_outline_rounded,
              hint: 'Email address',
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 18),

            // ── Blood Group & City ──────────────────────────────────────────
            LayoutBuilder(
              builder: (context, constraints) {
                final bloodField = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFieldLabel('Blood Group'),
                    const SizedBox(height: 6),
                    _buildTextInput(
                      controller: _bloodGroupCtrl,
                      icon: Icons.bloodtype_outlined,
                      hint: 'e.g. O+',
                    ),
                  ],
                );
                final cityField = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFieldLabel('City'),
                    const SizedBox(height: 6),
                    _buildTextInput(
                      controller: _cityCtrl,
                      icon: Icons.location_city_rounded,
                      hint: 'City',
                    ),
                  ],
                );
                if (constraints.maxWidth < 300) {
                  return Column(
                    children: [
                      bloodField,
                      const SizedBox(height: 18),
                      cityField,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: bloodField),
                    const SizedBox(width: 12),
                    Expanded(child: cityField),
                  ],
                );
              },
            ),
            const SizedBox(height: 18),

            // ── Known Allergies ─────────────────────────────────────────────
            _buildFieldLabel('Known Allergies / Medical Notes'),
            const SizedBox(height: 6),
            _buildTextInput(
              controller: _allergiesCtrl,
              icon: Icons.medical_information_outlined,
              hint: 'e.g. Penicillin allergy or None',
            ),
            const SizedBox(height: 18),

            // ── Emergency Contact ───────────────────────────────────────────
            _buildFieldLabel('Emergency Contact Phone'),
            const SizedBox(height: 6),
            _buildTextInput(
              controller: _emergencyCtrl,
              icon: Icons.phone_outlined,
              hint: '+91 phone number',
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 28),

            // ── Save Button ─────────────────────────────────────────────────
            PrimaryButton(
              label: 'Save Changes',
              onPressed: _isLoading ? null : _saveChanges,
              isLoading: _isLoading,
            ),
            const SizedBox(height: 36),
          ],
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String label, {bool isRequired = false}) {
    return Row(
      children: [
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
          ),
        ),
        if (isRequired) ...[
          const SizedBox(width: 4),
          const Text('*', style: TextStyle(color: AppColors.error)),
        ],
      ],
    );
  }

  Widget _buildTextInput({
    required TextEditingController controller,
    required IconData icon,
    required String hint,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w500),
        decoration: InputDecoration(
          prefixIcon: Icon(icon, size: 20, color: AppColors.primary),
          hintText: hint,
          hintStyle: AppTextStyles.caption.copyWith(fontSize: 13),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        ),
      ),
    );
  }
}
