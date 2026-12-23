import 'package:flutter/material.dart';
import '../../presentation/screens/checklist_screen.dart';
import '../../presentation/screens/create_revision_screen.dart';
import '../../presentation/screens/history_screen.dart';
import '../../presentation/screens/home_screen.dart';
import '../../presentation/screens/incidents_screen.dart';
import '../../presentation/screens/login_screen.dart';
import '../../presentation/screens/my_revisions_screen.dart';
import '../../presentation/screens/sync_screen.dart';

class AppRoutes {
  AppRoutes._();

  static const String login = '/login';
  static const String home = '/home';
  static const String myRevisions = '/revisions';
  static const String createRevision = '/revisions/create';
  static const String checklist = '/revisions/checklist';
  static const String incidents = '/revisions/incidents';
  static const String history = '/revisions/history';
  static const String sync = '/sync';

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final Widget page = switch (settings.name) {
      login => const LoginScreen(),
      home || '/' => const HomeScreen(),
      myRevisions => const MyRevisionsScreen(),
      createRevision => const CreateRevisionScreen(),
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
