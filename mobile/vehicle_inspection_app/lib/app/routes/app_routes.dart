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

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final Widget page = switch (settings.name) {
      splash || '/' => const SplashScreen(),
      login => const LoginScreen(),
      changePassword => const ChangePasswordScreen(),
      home => const HomeScreen(),
      profile => const ProfileScreen(),
      myInspections => const MyInspectionsScreen(),
      createInspection => const CreateInspectionScreen(),
      checklist => const ChecklistScreen(),
      incidents => const IncidentsScreen(),
      history => const HistoryScreen(),
      sync => const SyncScreen(),
      _ => const SplashScreen(),
    };

    // Smooth Hero-friendly transition into Login (520ms) and brief fade for other
    // root destinations so the dark institutional canvas transitions without white flashes.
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
