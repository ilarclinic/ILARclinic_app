import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

/// Reusable wrapper for Lottie animations.
///
/// Always reference an asset from [assets/lottie/].
/// The [fit] parameter defaults to [BoxFit.contain]; use [BoxFit.fitWidth]
/// for full-width bottom decorative animations.
class LottieLoader extends StatelessWidget {
  final String assetPath;
  final double? width;
  final double? height;
  final BoxFit fit;
  final bool repeat;
  final AlignmentGeometry alignment;

  const LottieLoader({
    super.key,
    required this.assetPath,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.repeat = true,
    this.alignment = Alignment.center,
  });

  @override
  Widget build(BuildContext context) {
    return Lottie.asset(
      assetPath,
      width: width,
      height: height,
      fit: fit,
      repeat: repeat,
      alignment: alignment,
      decoder: assetPath.endsWith('.lottie') || assetPath.endsWith('.zip')
          ? LottieComposition.decodeZip
          : null,
    );
  }
}
