import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/routes/app_routes.dart';
import '../providers/auth_provider.dart';

/// Initial loading gate that resolves the inspector's session before showing any screen.
///
/// Prevents [AppRoutes.home] from flashing momentarily before authentication is verified.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final authProvider = context.read<AuthProvider>();
      if (authProvider.status == AuthStatus.initial) {
        authProvider.initialize();
      } else {
        _redirectIfReady(authProvider.status);
      }
    });
  }

  void _redirectIfReady(AuthStatus status) {
    if (_navigated ||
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
    _redirectIfReady(status);

    return const Scaffold(
      backgroundColor: Color(0xFF0F293D),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'EMAPA',
                  style: TextStyle(
                    color: Color(0xFFF8FAFC),
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.5,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Revisión Vehicular',
                  style: TextStyle(
                    color: Color(0xFFCBD5E1),
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                SizedBox(height: 28),
                SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Color(0xFFF8FAFC),
                    ),
                  ),
                ),
                SizedBox(height: 14),
                Text(
                  'Verificando sesión…',
                  style: TextStyle(
                    color: Color(0xFFCBD5E1),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
