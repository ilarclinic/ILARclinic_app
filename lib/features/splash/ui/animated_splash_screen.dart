import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/providers/session_provider.dart';
import '../../../core/routing/app_router.dart';

/// Optional provider to override splash duration in tests.
final splashDurationProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 2150),
);

/// JioHotstar-inspired 60fps choreographed brand splash screen built around
/// `assets/logo/ilar_app_icon_source.jpg`.
class AnimatedSplashScreen extends ConsumerStatefulWidget {
  final VoidCallback? onCompleted;

  const AnimatedSplashScreen({super.key, this.onCompleted});

  @override
  ConsumerState<AnimatedSplashScreen> createState() =>
      _AnimatedSplashScreenState();
}

class _AnimatedSplashScreenState extends ConsumerState<AnimatedSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _auraFade;
  late final Animation<double> _starProgress;
  late final Animation<double> _logoFade;
  late final Animation<double> _logoScale;
  late final Animation<double> _shimmerProgress;
  late final Animation<double> _titleFade;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _exitFade;
  late final Animation<double> _exitScale;

  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    final duration = ref.read(splashDurationProvider);
    _controller = AnimationController(vsync: this, duration: duration);

    _auraFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.28, curve: Curves.easeOut),
    );
    _starProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.08, 0.52, curve: Curves.easeOutBack),
    );
    _logoFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.32, 0.58, curve: Curves.easeInOut),
    );
    _logoScale = Tween<double>(begin: 0.84, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.28, 0.62, curve: Curves.easeOutCubic),
      ),
    );
    _shimmerProgress = Tween<double>(begin: -1.2, end: 2.2).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.48, 0.80, curve: Curves.easeInOutSine),
      ),
    );
    _titleFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.50, 0.76, curve: Curves.easeOut),
    );
    _titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.28),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.50, 0.78, curve: Curves.easeOutCubic),
      ),
    );
    _exitFade = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.86, 1.0, curve: Curves.easeIn),
      ),
    );
    _exitScale = Tween<double>(begin: 1.0, end: 1.06).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.86, 1.0, curve: Curves.easeIn),
      ),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _finishSplash();
      }
    });

    if (duration == Duration.zero) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _finishSplash());
    } else {
      _controller.forward();
    }
  }

  void _finishSplash() {
    if (!mounted || _navigated) return;
    _navigated = true;

    if (widget.onCompleted != null) {
      widget.onCompleted!();
      return;
    }

    final session = ref.read(sessionProvider);
    final hasCompletedProfile = ref.read(initialHasCompletedProfileProvider);
    final target = homeRouteForSession(
      session,
      hasCompletedProfile: hasCompletedProfile,
    );
    context.go(target);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return FadeTransition(
            opacity: _exitFade,
            child: Transform.scale(
              scale: _exitScale.value,
              child: Container(
                width: double.infinity,
                height: double.infinity,
                decoration: const BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0, -0.06),
                    radius: 0.95,
                    colors: [
                      Color(0xFF0E172E),
                      Color(0xFF050814),
                      Color(0xFF000000),
                    ],
                  ),
                ),
                child: SafeArea(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // ── Prism Star + Logo Emblem + Gold Shimmer ──────────
                      SizedBox(
                        width: 268,
                        height: 268,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // Ambient sapphire + gold aura
                            Opacity(
                              opacity: (_auraFade.value * 0.75).clamp(0.0, 1.0),
                              child: Container(
                                width: 244,
                                height: 244,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF3B82F6)
                                          .withValues(alpha: 0.28),
                                      blurRadius: 56,
                                      spreadRadius: 8,
                                    ),
                                    BoxShadow(
                                      color: const Color(0xFFF59E0B)
                                          .withValues(alpha: 0.18),
                                      blurRadius: 42,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            // Staggered 6-point prism star bloom
                            CustomPaint(
                              size: const Size(252, 252),
                              painter: _PrismStarPainter(
                                progress: _starProgress.value.clamp(0.0, 1.2),
                                fadeOut: (1.0 - _logoFade.value * 0.45)
                                    .clamp(0.0, 1.0),
                              ),
                            ),

                            // Official Logo Emblem with Diagonal Gold Sheen
                            FadeTransition(
                              opacity: _logoFade,
                              child: Transform.scale(
                                scale: _logoScale.value,
                                child: ShaderMask(
                                  blendMode: BlendMode.srcATop,
                                  shaderCallback: (bounds) {
                                    final pos = _shimmerProgress.value;
                                    return LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Colors.transparent,
                                        Colors.transparent,
                                        const Color(0xFFFFF7D6)
                                            .withValues(alpha: 0.45),
                                        const Color(0xFFFDE68A)
                                            .withValues(alpha: 0.65),
                                        Colors.transparent,
                                        Colors.transparent,
                                      ],
                                      stops: [
                                        0.0,
                                        (pos - 0.18).clamp(0.0, 1.0),
                                        (pos - 0.06).clamp(0.0, 1.0),
                                        pos.clamp(0.0, 1.0),
                                        (pos + 0.14).clamp(0.0, 1.0),
                                        1.0,
                                      ],
                                    ).createShader(bounds);
                                  },
                                  child: ClipOval(
                                    child: Container(
                                      width: 228,
                                      height: 228,
                                      color: Colors.black,
                                      alignment: Alignment.center,
                                      child: Image.asset(
                                        'assets/logo/ilar_app_icon_source.jpg',
                                        width: 176,
                                        height: 176,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),

                      // ── Brand Wordmark & Tagline ───────────────────────────
                      SlideTransition(
                        position: _titleSlide,
                        child: FadeTransition(
                          opacity: _titleFade,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'ILAR CLINIC',
                                style: GoogleFonts.inter(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFFF8FAFC),
                                  letterSpacing: 3.8,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Holistic Women & Ortho Care',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFFCBD5E1)
                                      .withValues(alpha: 0.85),
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// CustomPainter rendering the 6 rainbow prism rays matching
/// `assets/logo/ilar_app_icon_source.jpg` in a staggered radial bloom.
class _PrismStarPainter extends CustomPainter {
  final double progress;
  final double fadeOut;

  _PrismStarPainter({
    required this.progress,
    required this.fadeOut,
  });

  static const List<Color> _rayColors = [
    Color(0xFFEF4444), // Top Red
    Color(0xFFF97316), // Top-Right Orange
    Color(0xFFFACC15), // Bottom-Right Yellow
    Color(0xFF22C55E), // Bottom Green
    Color(0xFF0EA5E9), // Bottom-Left Blue
    Color(0xFF8B5CF6), // Top-Left Purple
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (fadeOut <= 0.01) return;
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.width * 0.44;
    final innerRadius = size.width * 0.22;

    for (int i = 0; i < 6; i++) {
      // Stagger each ray slightly for a prism bloom effect
      final staggered = ((progress - i * 0.045) / 0.72).clamp(0.0, 1.15);
      if (staggered <= 0.0) continue;

      final angle = -math.pi / 2 + i * (math.pi / 3);
      final spread = math.pi / 6.6;
      final tipRadius = innerRadius + (maxRadius - innerRadius) * staggered;

      final tip = Offset(
        center.dx + tipRadius * math.cos(angle),
        center.dy + tipRadius * math.sin(angle),
      );
      final leftBase = Offset(
        center.dx + innerRadius * math.cos(angle - spread),
        center.dy + innerRadius * math.sin(angle - spread),
      );
      final rightBase = Offset(
        center.dx + innerRadius * math.cos(angle + spread),
        center.dy + innerRadius * math.sin(angle + spread),
      );

      final path = Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(leftBase.dx, leftBase.dy)
        ..lineTo(rightBase.dx, rightBase.dy)
        ..close();

      final paint = Paint()
        ..color = _rayColors[i]
            .withValues(alpha: (0.78 * fadeOut * staggered.clamp(0.0, 1.0)))
        ..style = PaintingStyle.fill;

      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PrismStarPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.fadeOut != fadeOut;
  }
}
