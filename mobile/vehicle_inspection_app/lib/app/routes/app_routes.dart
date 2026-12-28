import 'package:flutter/material.dart';
import '../../presentation/screens/checklist_screen.dart';
import '../../presentation/screens/create_inspection_screen.dart';
import '../../presentation/screens/history_screen.dart';
import '../../presentation/screens/home_screen.dart';
import '../../presentation/screens/incidents_screen.dart';
import '../../presentation/screens/login_screen.dart';
import '../../presentation/screens/my_inspections_screen.dart';
import '../../presentation/screens/splash_screen.dart';
import '../../presentation/screens/sync_screen.dart';
import '../../presentation/widgets/placeholder_screen.dart';

class AppRoutes {
  AppRoutes._();

  static const String splash = '/splash';
  static const String login = '/login';
  static const String changePassword = '/change-password';
  static const String home = '/home';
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
      changePassword => const PlaceholderScreen(
          title: 'Cambiar contraseña',
          routeName: changePassword,
        ),
      home => const HomeScreen(),
      myInspections => const MyInspectionsScreen(),
      createInspection => const CreateInspectionScreen(),
      checklist => const ChecklistScreen(),
      incidents => const IncidentsScreen(),
      history => const HistoryScreen(),
      sync => const SyncScreen(),
      _ => const SplashScreen(),
    };

    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => page,
    );
  }
}
