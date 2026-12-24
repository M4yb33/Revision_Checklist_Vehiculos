import 'package:flutter/material.dart';
import '../../app/routes/app_routes.dart';
import '../widgets/placeholder_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const _routes = <(String, String)>[
    ('Iniciar sesión', AppRoutes.login),
    ('Mis revisiones', AppRoutes.myInspections),
    ('Crear revisión', AppRoutes.createInspection),
    ('Checklist', AppRoutes.checklist),
    ('Novedades', AppRoutes.incidents),
    ('Historial', AppRoutes.history),
    ('Sincronización', AppRoutes.sync),
  ];

  @override
  Widget build(BuildContext context) {
    return PlaceholderScreen(
      title: 'Inicio',
      routeName: AppRoutes.home,
      extraBody: ListView.separated(
        itemCount: _routes.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final (label, route) = _routes[index];
          return Card(
            child: ListTile(
              title: Text(label),
              subtitle: Text(route),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).pushNamed(route),
            ),
          );
        },
      ),
    );
  }
}
