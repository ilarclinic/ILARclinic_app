import 'package:flutter/material.dart';

/// All design-system color tokens for the ILAR Clinic app.
/// Never use raw hex literals elsewhere in the codebase — always reference these.
class AppColors {
  AppColors._();

  // ── Brand ──────────────────────────────────────────────────────────────────
  static const Color primary   = Color(0xFF034DA2); // Blue
  static const Color secondary = Color(0xFF8873B4); // Purple
  static const Color tertiary  = Color(0xFF034DA2); // Green (same as primary per spec)

  // ── Backgrounds & Surfaces ─────────────────────────────────────────────────
  static const Color background = Color(0xFFFFFFFF);
  static const Color surface    = Color(0xFFEEF3FB); // Light blue-tinted fill

  // ── Text ───────────────────────────────────────────────────────────────────
  static const Color textDark  = Color(0xFF1A1A2E);
  static const Color textMuted = Color(0xFF8E8E93);

  // ── Semantic & Status ──────────────────────────────────────────────────────
  static const Color error     = Color(0xFFE53935);
  static const Color success   = Color(0xFF22C55E);
  static const Color warning   = Color(0xFFF59E0B);
  static const Color cancelled = Color(0xFFEF4444);

  // ── Structural & Component ─────────────────────────────────────────────────
  static const Color cardBorder        = Color(0xFFE2E8F0);
  static const Color divider           = Color(0xFFECEEF2);
  static const Color darkPillNav       = Color(0xFF1A1A2E);
  static const Color buttonDark        = Color(0xFF1A1A2E);

  // ── Tags & Notes ───────────────────────────────────────────────────────────
  static const Color tagUnavailableBg   = Color(0xFFFEF3C7);
  static const Color tagUnavailableText = Color(0xFFD97706);
  static const Color noteBannerBg       = Color(0xFFFFF9E6);
  static const Color noteBannerText     = Color(0xFF7A5A00);
  static const Color noteBannerIcon     = Color(0xFFE6A817);

  // ── Quick Access Circles ───────────────────────────────────────────────────
  static const Color quickCirclePurple     = Color(0xFFEDE7F6);
  static const Color quickCirclePurpleIcon = Color(0xFF7B1FA2);
  static const Color quickCircleBlue       = Color(0xFFE3F2FD);
  static const Color quickCircleBlueIcon   = Color(0xFF1565C0);
  static const Color quickCirclePink       = Color(0xFFFCE4EC);
  static const Color quickCirclePinkIcon   = Color(0xFFC62828);
  static const Color quickCircleOrange     = Color(0xFFFFF3E0);
  static const Color quickCircleOrangeIcon = Color(0xFFE65100);

  // ── Initials Avatar Colors ─────────────────────────────────────────────────
  static const Color initialsGreenBg   = Color(0xFFE8F5E9);
  static const Color initialsGreenText = Color(0xFF2E7D32);
  static const Color initialsPurpleBg  = Color(0xFFF3E5F5);
  static const Color initialsPurpleText= Color(0xFF7B1FA2);
}

/// Clinical dark mode palette using deep navy-slate surfaces and desaturated
/// accents to prevent optical halation and reduce eye fatigue.
class AppColorsDark {
  AppColorsDark._();

  static const Color background      = Color(0xFF0B1220);
  static const Color card            = Color(0xFF131C2E);
  static const Color elevated        = Color(0xFF1B263B);
  static const Color surfaceTint     = Color(0xFF162238);
  static const Color textPrimary     = Color(0xFFE2E8F0);
  static const Color textMuted       = Color(0xFF94A3B8);
  static const Color border          = Color(0xFF243247);
  static const Color divider         = Color(0xFF1F2D42);
  static const Color primaryAccent   = Color(0xFF60A5FA);
  static const Color primaryButtonBg = Color(0xFF2563EB);
  static const Color secondaryAccent = Color(0xFFA78BFA);
  static const Color navPill         = Color(0xFF162238);
  static const Color success         = Color(0xFF34D399);
  static const Color warning         = Color(0xFFFBBF24);
  static const Color error           = Color(0xFFF87171);
}

extension AppThemeColorsX on BuildContext {
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  Color get canvasBg =>
      isDarkMode ? AppColorsDark.background : AppColors.background;

  Color get cardBg =>
      isDarkMode ? AppColorsDark.card : Colors.white;

  Color get elevatedBg =>
      isDarkMode ? AppColorsDark.elevated : AppColors.surface;

  Color get surfaceTint =>
      isDarkMode ? AppColorsDark.surfaceTint : AppColors.surface;

  Color get textPrimary =>
      isDarkMode ? AppColorsDark.textPrimary : AppColors.textDark;

  Color get textMuted =>
      isDarkMode ? AppColorsDark.textMuted : AppColors.textMuted;

  Color get borderColor =>
      isDarkMode ? AppColorsDark.border : AppColors.cardBorder;

  Color get dividerColor =>
      isDarkMode ? AppColorsDark.divider : AppColors.divider;

  Color get primaryAccent =>
      isDarkMode ? AppColorsDark.primaryAccent : AppColors.primary;

  Color get primaryButtonBg =>
      isDarkMode ? AppColorsDark.primaryButtonBg : AppColors.primary;

  Color get secondaryAccent =>
      isDarkMode ? AppColorsDark.secondaryAccent : AppColors.secondary;

  Color get navPillBg =>
      isDarkMode ? AppColorsDark.navPill : AppColors.darkPillNav;

  Color get successFg =>
      isDarkMode ? AppColorsDark.success : AppColors.success;

  Color get warningFg =>
      isDarkMode ? AppColorsDark.warning : AppColors.warning;

  Color get errorFg =>
      isDarkMode ? AppColorsDark.error : AppColors.error;

  Color get inputFill =>
      isDarkMode ? AppColorsDark.elevated : AppColors.surface;
}


