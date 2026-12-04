import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// Renders the ILAR Clinic logo as a circle with a soft brand shadow.
///
/// Always use [ClipOval] — never [ClipRRect] with a partial radius —
/// to guarantee a perfect circle on all devices.
class AppLogo extends StatelessWidget {
  final double size;

  const AppLogo({super.key, this.size = 100});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.14),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipOval(
        child: Image.asset(
          'assets/logo/ilar_clinic_logo_png_192x192.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}
