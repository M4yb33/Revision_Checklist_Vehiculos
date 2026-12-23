import 'package:flutter/material.dart';
import '../../app/routes/app_routes.dart';
import '../widgets/placeholder_screen.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(
      title: 'Historial',
      routeName: AppRoutes.history,
    );
  }
}
