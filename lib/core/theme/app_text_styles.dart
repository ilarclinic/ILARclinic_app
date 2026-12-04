import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

/// All typography definitions for the ILAR Clinic app.
/// Every text widget must reference one of these styles — no inline TextStyle.
class AppTextStyles {
  AppTextStyles._();

  static TextStyle get headline => GoogleFonts.inter(
        fontWeight: FontWeight.w700,
        fontSize: 26,
        color: AppColors.primary,
        letterSpacing: -0.3,
      );

  static TextStyle get subtitle => GoogleFonts.inter(
        fontWeight: FontWeight.w600,
        fontSize: 16,
        color: AppColors.textDark,
      );

  static TextStyle get body => GoogleFonts.inter(
        fontWeight: FontWeight.w400,
        fontSize: 14,
        color: AppColors.textDark,
        height: 1.4,
      );

  static TextStyle get caption => GoogleFonts.inter(
        fontWeight: FontWeight.w400,
        fontSize: 12,
        color: AppColors.textMuted,
      );

  static TextStyle get button => GoogleFonts.inter(
        fontWeight: FontWeight.w600,
        fontSize: 16,
        color: Colors.white,
        letterSpacing: 0.2,
      );

  static TextStyle get muted => GoogleFonts.inter(
        fontWeight: FontWeight.w400,
        fontSize: 14,
        color: AppColors.textMuted,
      );

  /// Underlined link text used inside RichText consent labels.
  static TextStyle get link => GoogleFonts.inter(
        fontWeight: FontWeight.w500,
        fontSize: 14,
        color: AppColors.secondary,
        decoration: TextDecoration.underline,
        decorationColor: AppColors.secondary,
        height: 1.4,
      );

  static TextStyle get titleLarge => GoogleFonts.inter(
        fontWeight: FontWeight.w800,
        fontSize: 22,
        color: AppColors.textDark,
      );

  static TextStyle get titleMedium => GoogleFonts.inter(
        fontWeight: FontWeight.w700,
        fontSize: 18,
        color: AppColors.textDark,
      );

  static TextStyle get titleSmall => GoogleFonts.inter(
        fontWeight: FontWeight.w700,
        fontSize: 15,
        color: AppColors.textDark,
      );

  static TextStyle get captionBold => GoogleFonts.inter(
        fontWeight: FontWeight.w700,
        fontSize: 12,
        color: AppColors.textDark,
      );

  static TextStyle get label => GoogleFonts.inter(
        fontWeight: FontWeight.w600,
        fontSize: 13,
        color: AppColors.textDark,
      );

  static TextStyle get badge => GoogleFonts.inter(
        fontWeight: FontWeight.w700,
        fontSize: 11,
        letterSpacing: 0.8,
      );

  static TextStyle get error => GoogleFonts.inter(
        fontWeight: FontWeight.w400,
        fontSize: 13,
        color: AppColors.error,
      );
}

