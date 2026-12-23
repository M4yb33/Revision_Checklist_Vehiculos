import 'package:flutter/material.dart';
import '../../app/routes/app_routes.dart';
import '../widgets/placeholder_screen.dart';

class CreateRevisionScreen extends StatelessWidget {
  const CreateRevisionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(
      title: 'Crear revisión',
      routeName: AppRoutes.createRevision,
    );
  }
}
