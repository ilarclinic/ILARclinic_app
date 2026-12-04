import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// +91-prefixed phone number input field.
///
/// Enforces at the formatter level (before validation):
/// • Digits only — letters, symbols, spaces are silently rejected.
/// • Maximum 10 characters.
///
/// Visual border transitions:
/// • Idle    → [AppColors.surface] (subtle tinted fill, barely-visible border)
/// • Focused → [AppColors.primary] (blue)
/// • Error   → [AppColors.error]   (red)
class PhoneTextField extends StatefulWidget {
  final TextEditingController controller;
  final String? errorText;
  final ValueChanged<String>? onChanged;

  const PhoneTextField({
    super.key,
    required this.controller,
    this.errorText,
    this.onChanged,
  });

  @override
  State<PhoneTextField> createState() => _PhoneTextFieldState();
}

class _PhoneTextFieldState extends State<PhoneTextField> {
  bool _isFocused = false;

  Color get _borderColor {
    if (widget.errorText != null) return AppColors.error;
    if (_isFocused) return AppColors.primary;
    return AppColors.surface;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Focus(
          onFocusChange: (focused) => setState(() => _isFocused = focused),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _borderColor, width: 1.5),
            ),
            child: Row(
              children: [
                // +91 prefix
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    '+91',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                // Vertical divider
                Container(
                  width: 1.2,
                  height: 22,
                  color: AppColors.primary.withValues(alpha: 0.25),
                ),
                // Input
                Expanded(
                  child: TextFormField(
                    controller: widget.controller,
                    keyboardType: TextInputType.phone,
                    style: AppTextStyles.body.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                    inputFormatters: [
                      // Strip any non-digit characters (letters, symbols, spaces)
                      FilteringTextInputFormatter.digitsOnly,
                      // Hard-cap at 10 digits
                      LengthLimitingTextInputFormatter(10),
                    ],
                    onChanged: widget.onChanged,
                    decoration: InputDecoration(
                      hintText: 'Phone number',
                      hintStyle: AppTextStyles.body.copyWith(
                        color: AppColors.textMuted,
                        fontSize: 15,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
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
        // Inline error text
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: widget.errorText != null
              ? Padding(
                  key: const ValueKey('error'),
                  padding: const EdgeInsets.only(top: 6, left: 4),
                  child: Text(widget.errorText!, style: AppTextStyles.error),
                )
              : const SizedBox(key: ValueKey('empty'), height: 0),
        ),
      ],
    );
  }
}
