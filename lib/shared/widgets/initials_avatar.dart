import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_colors.dart';

/// Monogram initials avatar matching the reference UI.
class InitialsAvatar extends StatelessWidget {
  final String initials;
  final double size;
  final Color? backgroundColor;
  final Color? textColor;
  final double? fontSize;

  const InitialsAvatar({
    super.key,
    required this.initials,
    this.size = 44,
    this.backgroundColor,
    this.textColor,
    this.fontSize,
  });

  /// Factory for Dr. Ramprasath (green tint from screenshot).
  factory InitialsAvatar.ramprasath({double size = 44}) {
    return InitialsAvatar(
      initials: 'DR',
      size: size,
      backgroundColor: AppColors.initialsGreenBg,
      textColor: AppColors.initialsGreenText,
    );
  }

  /// Factory for Dr. Anuradha (purple tint from screenshot).
  factory InitialsAvatar.anuradha({double size = 44}) {
    return InitialsAvatar(
      initials: 'LA',
      size: size,
      backgroundColor: AppColors.initialsPurpleBg,
      textColor: AppColors.initialsPurpleText,
    );
  }

  /// Auto-assigns tint based on doctor initials or ID.
  factory InitialsAvatar.forDoctor(String initialsOrId, {double size = 44}) {
    if (initialsOrId.toUpperCase().contains('DR') ||
        initialsOrId.toLowerCase().contains('ram')) {
      return InitialsAvatar.ramprasath(size: size);
    }
    return InitialsAvatar.anuradha(size: size);
  }

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? AppColors.secondary.withValues(alpha: 0.15);
    final fg = textColor ?? AppColors.primary;
    final fSize = fontSize ?? (size * 0.38);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initials.toUpperCase(),
        style: GoogleFonts.inter(
          fontSize: fSize,
          fontWeight: FontWeight.w700,
          color: fg,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
