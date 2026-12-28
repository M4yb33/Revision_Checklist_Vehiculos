import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/routes/app_routes.dart';
import '../../app/theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../widgets/emapa_logo_badge.dart';

/// Institutional EMAPA splash screen with a continuous 2-phase entrance before
/// handing off `Emapa.png` via [Hero] to [LoginScreen]:
///
/// 1. Phase 1 (`0.00–0.36`): Water drop falls and expands into concentric ripples.
/// 2. Phase 2 (`0.34–0.80`): Reveals only `Emapa.png` progressively from the ripple.
/// 3. Phase 3 (transition): `Hero(tag: EmapaLogoBadge.heroTag)` lifts and scales
///    `Emapa.png` seamlessly into the login header once session check completes.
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
            final logoHeight = compact ? 84.0 : 108.0;

            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final t = _controller.value;

                    // Phase 1: water drop falls (0.00 -> 0.34) and expands into ripples (0.30 -> 0.68)
                    final dropProgress =
                        Curves.easeInCubic.transform(_interval(t, 0.0, 0.34));
                    final dropOpacity = t < 0.06
                        ? _interval(t, 0.0, 0.06)
                        : (t < 0.32 ? 1.0 : 1.0 - _interval(t, 0.32, 0.40));
                    final rippleProgress =
                        Curves.easeOutCubic.transform(_interval(t, 0.30, 0.68));

                    // Phase 2: progressive reveal of Emapa.png only (0.36 -> 0.80)
                    final revealT =
                        Curves.easeOutCubic.transform(_interval(t, 0.36, 0.80));
                    final logoOpacity =
                        Curves.easeOut.transform(_interval(t, 0.36, 0.72));
                    final logoScale = 0.86 + (0.14 * revealT);

                    // Subtle status caption while session verification finishes (0.78 -> 1.00)
                    final statusOpacity =
                        Curves.easeOut.transform(_interval(t, 0.78, 1.0));

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 240,
                          height: compact ? 168 : 210,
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
                              Opacity(
                                opacity: logoOpacity,
                                child: Transform.scale(
                                  scale: logoScale,
                                  child: ClipOval(
                                    clipper: _CircularRevealClipper(
                                      fraction: revealT,
                                    ),
                                    child: Hero(
                                      tag: EmapaLogoBadge.heroTag,
                                      child: Material(
                                        type: MaterialType.transparency,
                                        child: EmapaLogoBadge(
                                          key: const Key('splash_primary_logo'),
                                          height: logoHeight,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: compact ? 14 : 22),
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
                              SizedBox(height: 12),
                              SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.0,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    AppColors.waterAccent,
                                  ),
                                ),
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Verificando sesión…',
                                style: TextStyle(
                                  color: Color(0xFFCBD5E1),
                                  fontSize: 12,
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

class _CircularRevealClipper extends CustomClipper<Rect> {
  const _CircularRevealClipper({required this.fraction});

  final double fraction;

  @override
  Rect getClip(Size size) {
    if (fraction >= 0.99) {
      return Rect.fromLTWH(0, 0, size.width, size.height);
    }
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius =
        math.sqrt(size.width * size.width + size.height * size.height) * 0.55;
    final radius = maxRadius * fraction;
    return Rect.fromCircle(center: center, radius: radius);
  }

  @override
  bool shouldReclip(covariant _CircularRevealClipper oldClipper) {
    return oldClipper.fraction != fraction;
  }
}

/// Draws a falling water drop with subtle specular highlight followed by
/// three concentric expanding water ripples on impact.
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
      final dropY = 12 + (impactY - 12) * dropProgress;
      const baseRadius = 8.0;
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

      // Subtle specular highlight inside the water drop
      final highlightPaint = Paint()
        ..color = Colors.white.withValues(alpha: dropOpacity * 0.55)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(
        Offset(centerX - 2.2, dropY + 0.5),
        2.0,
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
