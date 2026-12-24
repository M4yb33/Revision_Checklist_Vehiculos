import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vehicle_inspection_app/app/routes/app_routes.dart';
import 'package:vehicle_inspection_app/main.dart';

void main() {
  testWidgets('navigates across all base application routes', (tester) async {
    await tester.pumpWidget(const VehicleInspectionApp());
    expect(find.text('Inicio'), findsOneWidget);

    final expectedRoutes = <String, String>{
      AppRoutes.login: 'Iniciar sesión',
      AppRoutes.myInspections: 'Mis revisiones',
      AppRoutes.createInspection: 'Crear revisión',
      AppRoutes.checklist: 'Checklist',
      AppRoutes.incidents: 'Novedades',
      AppRoutes.history: 'Historial',
      AppRoutes.sync: 'Sincronización',
    };

    for (final entry in expectedRoutes.entries) {
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pushNamed(entry.key);
      await tester.pumpAndSettle();

      expect(find.text(entry.value), findsWidgets);

      navigator.pop();
      await tester.pumpAndSettle();
    }
  });
}
