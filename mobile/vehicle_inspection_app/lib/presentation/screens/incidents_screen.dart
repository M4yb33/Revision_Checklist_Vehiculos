import 'package:flutter/material.dart';
import '../../app/routes/app_routes.dart';
import '../widgets/placeholder_screen.dart';

class IncidentsScreen extends StatelessWidget {
  const IncidentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(
      title: 'Novedades',
      routeName: AppRoutes.incidents,
    );
  }
}
