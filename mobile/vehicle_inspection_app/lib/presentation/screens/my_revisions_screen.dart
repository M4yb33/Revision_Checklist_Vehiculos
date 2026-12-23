import 'package:flutter/material.dart';
import '../../app/routes/app_routes.dart';
import '../widgets/placeholder_screen.dart';

class MyRevisionsScreen extends StatelessWidget {
  const MyRevisionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(
      title: 'Mis revisiones',
      routeName: AppRoutes.myRevisions,
    );
  }
}
