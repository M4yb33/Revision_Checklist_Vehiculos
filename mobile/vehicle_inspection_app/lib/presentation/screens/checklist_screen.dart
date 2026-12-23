import 'package:flutter/material.dart';
import '../../app/routes/app_routes.dart';
import '../widgets/placeholder_screen.dart';

class ChecklistScreen extends StatelessWidget {
  const ChecklistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(
      title: 'Checklist',
      routeName: AppRoutes.checklist,
    );
  }
}
