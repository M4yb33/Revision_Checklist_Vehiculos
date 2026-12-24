import 'package:flutter/material.dart';
import '../../app/routes/app_routes.dart';
import '../widgets/placeholder_screen.dart';

class CreateInspectionScreen extends StatelessWidget {
  const CreateInspectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(
      title: 'Crear revisión',
      routeName: AppRoutes.createInspection,
    );
  }
}
