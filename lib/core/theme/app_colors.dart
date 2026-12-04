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

