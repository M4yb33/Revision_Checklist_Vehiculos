import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../presentation/providers/auth_provider.dart';
import 'app_routes.dart';

/// Route-level authentication gate that prevents any private screen from
/// rendering before a real, active authentication session exists in memory.
class AuthGuard extends StatefulWidget {
  const AuthGuard({
    super.key,
    required this.child,
    this.requirePasswordChangeOnly = false,
  });

  final Widget child;
  final bool requirePasswordChangeOnly;

  @override
  State<AuthGuard> createState() => _AuthGuardState();
}

class _AuthGuardState extends State<AuthGuard> {
  String? _scheduledRedirect;

  void _scheduleRedirect(String route) {
    if (_scheduledRedirect == route) {
      return;
    }
    _scheduledRedirect = route;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushNamedAndRemoveUntil(route, (_) => false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (widget.requirePasswordChangeOnly) {
      if (auth.requiresPasswordChange || auth.isAuthenticated) {
        _scheduledRedirect = null;
        return widget.child;
      }
      _scheduleRedirect(AppRoutes.login);
      return const _RedirectPlaceholder();
    }

    if (auth.requiresPasswordChange) {
      _scheduleRedirect(AppRoutes.changePassword);
      return const _RedirectPlaceholder();
    }

    if (!auth.isAuthenticated) {
      _scheduleRedirect(AppRoutes.login);
      return const _RedirectPlaceholder();
    }

    _scheduledRedirect = null;
    return widget.child;
  }
}

class _RedirectPlaceholder extends StatelessWidget {
  const _RedirectPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}
