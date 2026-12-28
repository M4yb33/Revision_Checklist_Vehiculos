import 'package:flutter/material.dart';

import '../../presentation/screens/change_password_screen.dart';
import '../../presentation/screens/checklist_screen.dart';
import '../../presentation/screens/create_inspection_screen.dart';
import '../../presentation/screens/history_screen.dart';
import '../../presentation/screens/home_screen.dart';
import '../../presentation/screens/incidents_screen.dart';
import '../../presentation/screens/login_screen.dart';
import '../../presentation/screens/my_inspections_screen.dart';
import '../../presentation/screens/profile_screen.dart';
import '../../presentation/screens/splash_screen.dart';
import '../../presentation/screens/sync_screen.dart';
import 'auth_guard.dart';

class AppRoutes {
  AppRoutes._();

  static const String splash = '/splash';
  static const String login = '/login';
  static const String changePassword = '/change-password';
  static const String home = '/home';
  static const String profile = '/profile';
  static const String myInspections = '/inspections';
  static const String createInspection = '/inspections/create';
  static const String checklist = '/inspections/checklist';
  static const String incidents = '/inspections/incidents';
  static const String history = '/inspections/history';
  static const String sync = '/sync';

  static bool isPublicRoute(String? name) =>
      name == null || name == splash || name == '/' || name == login;

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final Widget page = switch (settings.name) {
      splash || '/' => const SplashScreen(),
      login => const LoginScreen(),
      changePassword => const AuthGuard(
          requirePasswordChangeOnly: true,
          child: ChangePasswordScreen(),
        ),
      home => const AuthGuard(child: HomeScreen()),
      profile => const AuthGuard(child: ProfileScreen()),
      myInspections => const AuthGuard(child: MyInspectionsScreen()),
      createInspection => const AuthGuard(child: CreateInspectionScreen()),
      checklist => const AuthGuard(child: ChecklistScreen()),
      incidents => const AuthGuard(child: IncidentsScreen()),
      history => const AuthGuard(child: HistoryScreen()),
      sync => const AuthGuard(child: SyncScreen()),
      _ => const SplashScreen(),
    };

    if (settings.name == login) {
      return PageRouteBuilder<void>(
        settings: settings,
        transitionDuration: const Duration(milliseconds: 520),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (context, animation, _, child) {
          if (MediaQuery.disableAnimationsOf(context)) {
            return child;
          }
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeInOutCubic,
            ),
            child: child,
          );
        },
      );
    }

    if (settings.name == home ||
        settings.name == changePassword ||
        settings.name == splash ||
        settings.name == '/') {
      return PageRouteBuilder<void>(
        settings: settings,
        transitionDuration: const Duration(milliseconds: 240),
        reverseTransitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (context, animation, _, child) {
          if (MediaQuery.disableAnimationsOf(context)) {
            return child;
          }
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOut,
            ),
            child: child,
          );
        },
      );
    }

    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => page,
    );
  }
}
