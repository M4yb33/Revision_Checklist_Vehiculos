import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/routes/app_routes.dart';
import '../../app/theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../widgets/emapa_logo_badge.dart';

/// Institutional EMAPA splash screen with a continuous multi-step sequence:
///
/// 1. Institutional deep-navy canvas (`#0D274A`).
/// 2. Water drop appears and falls smoothly (`0.00–0.32`).
/// 3. Concentric water ripples expand on impact (`0.28–0.64`).
/// 4. Circular reveal brings `Emapa.png` cleanly into view (`0.34–0.74`).
/// 5. Logo rises smoothly toward its upper anchor (`0.72–0.96`).
/// 6. Seamless [Hero] handoff into [LoginScreen] once initialization finishes.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  static const Duration animationDuration = Duration(milliseconds: 1900);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _animationStarted = false;
  bool _animationCompleted = false;
  bool _navigated = false;
  bool _assetsPrecached = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: SplashScreen.animationDuration,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_animationCompleted) {
          setState(() => _animationCompleted = true);
          _tryNavigate(context.read<AuthProvider>().status);
        }
      });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final authProvider = context.read<AuthProvider>();
      if (authProvider.status == AuthStatus.initial) {
        authProvider.initialize();
      }
      _startAnimationIfNeeded();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_assetsPrecached) {
      _assetsPrecached = true;
      // Preload institutional emblem before the reveal phase (0.34) so slower
      // devices/renderers never show an empty container during the animation.
      precacheImage(
        const AssetImage(EmapaLogoBadge.emblemAssetPath),
        context,
      ).catchError((_) {});
    }
    _startAnimationIfNeeded();
  }

  void _startAnimationIfNeeded() {
    if (_animationStarted) {
      return;
    }
    _animationStarted = true;

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _controller.value = 1.0;
      _animationCompleted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _tryNavigate(context.read<AuthProvider>().status);
        }
      });
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _tryNavigate(AuthStatus status) {
    if (_navigated ||
        !_animationCompleted ||
        status == AuthStatus.initial ||
        status == AuthStatus.loading) {
      return;
    }

    final targetRoute = switch (status) {
      AuthStatus.authenticated || AuthStatus.offlineLimited => AppRoutes.home,
      AuthStatus.passwordChangeRequired => AppRoutes.changePassword,
      AuthStatus.unauthenticated => AppRoutes.login,
      AuthStatus.initial || AuthStatus.loading => null,
    };

    if (targetRoute == null) {
      return;
    }

    _navigated = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushReplacementNamed(targetRoute);
    });
  }

  @override
  Widget build(BuildContext context) {
    final status = context.select<AuthProvider, AuthStatus>((p) => p.status);
    _tryNavigate(status);

    return Scaffold(
      backgroundColor: AppColors.headerDark,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 520;
            final availableWidth =
                math.max(180.0, constraints.maxWidth - 48.0);
            final stageWidth = math
                .min(availableWidth, compact ? 220.0 : 280.0)
                .clamp(180.0, 280.0);
            final stageHeight =
                (constraints.maxHeight * (compact ? 0.30 : 0.28))
                    .clamp(150.0, 220.0);
            final logoHeight =
                (stageHeight * 0.50).clamp(76.0, 108.0);

            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final t = _controller.value;

                    // Phase 1–2: water drop falls (0.00 -> 0.32) and ripples expand (0.28 -> 0.64)
                    final dropProgress =
                        Curves.easeInCubic.transform(_interval(t, 0.0, 0.32));
                    final dropOpacity = t < 0.06
                        ? _interval(t, 0.0, 0.06)
                        : (t < 0.30 ? 1.0 : 1.0 - _interval(t, 0.30, 0.38));
                    final rippleProgress =
                        Curves.easeOutCubic.transform(_interval(t, 0.28, 0.64));

                    // Phase 3–4: progressive reveal of Emapa.png (0.34 -> 0.74)
                    final revealT =
                        Curves.easeOutCubic.transform(_interval(t, 0.34, 0.74));
                    final logoOpacity =
                        Curves.easeOut.transform(_interval(t, 0.34, 0.68));
                    final logoScale = 0.88 + (0.12 * revealT);

                    // Phase 5: smooth upward lift toward login header position (0.72 -> 0.96)
                    final liftT =
                        Curves.easeOutCubic.transform(_interval(t, 0.72, 0.96));
                    final liftOffsetY = -(stageHeight * 0.10) * liftT;

                    final statusOpacity =
                        Curves.easeOut.transform(_interval(t, 0.74, 0.98));

                    final logoHero = Hero(
                      tag: EmapaLogoBadge.heroTag,
                      child: Material(
                        type: MaterialType.transparency,
                        child: EmapaLogoBadge(
                          key: const Key('splash_primary_logo'),
                          height: logoHeight,
                        ),
                      ),
                    );

                    final revealedLogo = revealT >= 0.99
                        ? logoHero
                        : ClipPath(
                            key: const Key('splash_reveal_clip'),
                            clipper: _CircularRevealPathClipper(
                              fraction: revealT,
                            ),
                            child: logoHero,
                          );

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: stageWidth,
                          height: stageHeight,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: _WaterDropRipplePainter(
                                    dropProgress: dropProgress,
                                    dropOpacity: dropOpacity,
                                    rippleProgress: rippleProgress,
                                  ),
                                ),
                              ),
                              Transform.translate(
                                offset: Offset(0, liftOffsetY),
                                child: Opacity(
                                  opacity: logoOpacity,
                                  child: Transform.scale(
                                    scale: logoScale,
                                    child: revealedLogo,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: compact ? 8 : 14),
                        Opacity(
                          opacity: statusOpacity,
                          child: const Column(
                            children: [
                              Text(
                                'Revisión de Vehículos',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'EP-EMAPA Ambato',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.headerSubtitle,
                                  fontSize: 13,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              SizedBox(height: 16),
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.0,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    AppColors.waterAccent,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  double _interval(double value, double begin, double end) {
    if (value <= begin) {
      return 0.0;
    }
    if (value >= end) {
      return 1.0;
    }
    return (value - begin) / (end - begin);
  }
}

class _CircularRevealPathClipper extends CustomClipper<Path> {
  const _CircularRevealPathClipper({required this.fraction});

  final double fraction;

  @override
  Path getClip(Size size) {
    if (fraction >= 0.99) {
      return Path()..addRect(Offset.zero & size);
    }
    if (fraction <= 0.01) {
      return Path();
    }
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius =
        math.sqrt(size.width * size.width + size.height * size.height) * 0.55;
    final radius = maxRadius * fraction;
    return Path()..addOval(Rect.fromCircle(center: center, radius: radius));
  }

  @override
  bool shouldReclip(covariant _CircularRevealPathClipper oldClipper) {
    return oldClipper.fraction != fraction;
  }
}

class _WaterDropRipplePainter extends CustomPainter {
  const _WaterDropRipplePainter({
    required this.dropProgress,
    required this.dropOpacity,
    required this.rippleProgress,
  });

  final double dropProgress;
  final double dropOpacity;
  final double rippleProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    final impactY = size.height / 2;

    if (dropOpacity > 0.01) {
      final startY = (size.height * 0.06).clamp(8.0, 16.0);
      final dropY = startY + (impactY - startY) * dropProgress;
      final baseRadius = (size.height * 0.042).clamp(6.5, 9.5);
      final stretch = 1.0 + (0.28 * dropProgress);

      final dropPath = Path()
        ..moveTo(centerX, dropY - baseRadius * 2.0 * stretch)
        ..quadraticBezierTo(
          centerX + baseRadius * 1.2,
          dropY - baseRadius * 0.15,
          centerX,
          dropY + baseRadius,
        )
        ..quadraticBezierTo(
          centerX - baseRadius * 1.2,
          dropY - baseRadius * 0.15,
          centerX,
          dropY - baseRadius * 2.0 * stretch,
        )
        ..close();

      final dropPaint = Paint()
        ..color = AppColors.waterAccent.withValues(alpha: dropOpacity)
        ..style = PaintingStyle.fill;
      canvas.drawPath(dropPath, dropPaint);

      final highlightPaint = Paint()
        ..color = Colors.white.withValues(alpha: dropOpacity * 0.55)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(
        Offset(centerX - baseRadius * 0.27, dropY + baseRadius * 0.06),
        baseRadius * 0.25,
        highlightPaint,
      );
    }

    if (rippleProgress > 0.0 && rippleProgress < 1.0) {
      final maxRadius = math.min(size.width, size.height) * 0.5;

      _drawRing(
        canvas: canvas,
        center: Offset(centerX, impactY),
        progress: rippleProgress,
        maxRadius: maxRadius,
        color: AppColors.waterAccent,
        maxAlpha: 0.72,
        strokeWidth: 2.6,
      );

      final secondT = (rippleProgress - 0.14).clamp(0.0, 1.0);
      if (secondT > 0.0) {
        _drawRing(
          canvas: canvas,
          center: Offset(centerX, impactY),
          progress: secondT,
          maxRadius: maxRadius * 0.80,
          color: Colors.white,
          maxAlpha: 0.45,
          strokeWidth: 1.8,
        );
      }

      final thirdT = (rippleProgress - 0.28).clamp(0.0, 1.0);
      if (thirdT > 0.0) {
        _drawRing(
          canvas: canvas,
          center: Offset(centerX, impactY),
          progress: thirdT,
          maxRadius: maxRadius * 0.58,
          color: AppColors.waterAccent,
          maxAlpha: 0.40,
          strokeWidth: 1.4,
        );
      }
    }
  }

  void _drawRing({
    required Canvas canvas,
    required Offset center,
    required double progress,
    required double maxRadius,
    required Color color,
    required double maxAlpha,
    required double strokeWidth,
  }) {
    final radius = 10 + (maxRadius - 10) * progress;
    final alpha = (1.0 - progress) * maxAlpha;
    final paint = Paint()
      ..color = color.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * (1.0 - progress * 0.45);
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _WaterDropRipplePainter oldDelegate) {
    return oldDelegate.dropProgress != dropProgress ||
        oldDelegate.dropOpacity != dropOpacity ||
        oldDelegate.rippleProgress != rippleProgress;
  }
}
