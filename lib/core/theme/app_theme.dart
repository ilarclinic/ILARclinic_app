import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

/// Wires the complete Material 3 [ThemeData] for the ILAR Clinic app.
class AppTheme {
  AppTheme._();

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.light,
        ).copyWith(
          primary: AppColors.primary,
          secondary: AppColors.secondary,
          surface: AppColors.background,
          error: AppColors.error,
        ),
        textTheme: GoogleFonts.interTextTheme(ThemeData.light().textTheme),
        // Checkbox global defaults
        checkboxTheme: CheckboxThemeData(
          fillColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return AppColors.primary;
            return Colors.transparent;
          }),
          checkColor: WidgetStateProperty.all(Colors.white),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
          ),
          side: const BorderSide(color: AppColors.primary, width: 1.5),
          overlayColor: WidgetStateProperty.all(
            AppColors.primary.withValues(alpha: 0.08),
          ),
        ),
        // Remove all default splash / highlight visuals from buttons
        splashFactory: InkRipple.splashFactory,
      );
}
