import 'package:flutter/material.dart';
import '../../presentation/screens/checklist_screen.dart';
import '../../presentation/screens/create_inspection_screen.dart';
import '../../presentation/screens/history_screen.dart';
import '../../presentation/screens/home_screen.dart';
import '../../presentation/screens/incidents_screen.dart';
import '../../presentation/screens/login_screen.dart';
import '../../presentation/screens/my_inspections_screen.dart';
import '../../presentation/screens/sync_screen.dart';

class AppRoutes {
  AppRoutes._();

  static const String login = '/login';
  static const String home = '/home';
  static const String myInspections = '/inspections';
  static const String createInspection = '/inspections/create';
  static const String checklist = '/inspections/checklist';
  static const String incidents = '/inspections/incidents';
  static const String history = '/inspections/history';
  static const String sync = '/sync';

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final Widget page = switch (settings.name) {
      login => const LoginScreen(),
      home || '/' => const HomeScreen(),
      myInspections => const MyInspectionsScreen(),
      createInspection => const CreateInspectionScreen(),
      checklist => const ChecklistScreen(),
      incidents => const IncidentsScreen(),
      history => const HistoryScreen(),
      sync => const SyncScreen(),
      _ => const HomeScreen(),
    };

    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => page,
    );
  }
}
