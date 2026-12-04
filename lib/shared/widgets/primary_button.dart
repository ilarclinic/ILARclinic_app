import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import 'lottie_loader.dart';

/// Full-width primary CTA button used on Sign In and OTP screens.
///
/// - Pass [onPressed] as [null] to disable (button turns translucent).
/// - Set [isLoading] to [true] to swap the label for a small loading Lottie.
/// - No border, no stroke — flat elevation only.
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.45),
          foregroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          overlayColor: AppColors.secondary.withValues(alpha: 0.2),
          padding: EdgeInsets.zero,
        ),
        child: isLoading
            ? Transform.scale(
                scale: 1.7,
                child: const LottieLoader(
                  assetPath: 'assets/lottie/loading.json',
                  width: 44,
                  height: 44,
                ),
              )
            : Text(label, style: AppTextStyles.button),
      ),
    );
  }
}
