import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vehicle_inspection_app/app/routes/app_routes.dart';
import 'package:vehicle_inspection_app/core/sync/pending_sync_counter.dart';
import 'package:vehicle_inspection_app/domain/entities/auth_session.dart';
import 'package:vehicle_inspection_app/domain/entities/inspector_profile.dart';
import 'package:vehicle_inspection_app/domain/repositories/auth_repository.dart';
import 'package:vehicle_inspection_app/main.dart';
import 'package:vehicle_inspection_app/presentation/providers/auth_provider.dart';

InspectorProfile _testProfile({bool mustChangePassword = false}) {
  return InspectorProfile(
    id: 1,
    identification: '0100000017',
    firstName: 'Carlos Andres',
    lastName: 'Mendoza Paredes',
    email: 'inspector1@empresa.local',
    phone: '0991112233',
    role: 'INSPECTOR',
    active: true,
    mustChangePassword: mustChangePassword,
  );
}

class _StubAuthRepository implements AuthRepository {
  _StubAuthRepository({
    this.storedToken = false,
    this.profileCompleter,
    this.profile,
  });

  final bool storedToken;
  final Completer<InspectorProfile>? profileCompleter;
  final InspectorProfile? profile;

  @override
  Future<bool> hasStoredToken() async => storedToken;

  @override
  Future<String?> getStoredToken() async => null;

  @override
  Future<InspectorProfile> getCurrentProfile() {
    if (profileCompleter != null) {
      return profileCompleter!.future;
    }
    return Future<InspectorProfile>.value(profile ?? _testProfile());
  }

  @override
  Future<InspectorProfile?> getCachedProfile() async => profile;

  @override
  Future<InspectorProfile> updateProfile({
    required String email,
    String? phone,
  }) =>
      throw UnimplementedError();

  @override
  Future<AuthSession> login({
    required String identification,
    required String password,
  }) =>
      throw UnimplementedError();

  @override
  Future<AuthSession> changePassword({
    required String currentPassword,
    required String newPassword,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> logoutLocal() async {}
}

void main() {
  testWidgets('navigates across all base application routes', (tester) async {
    final authProvider = AuthProvider(
      repository: _StubAuthRepository(
        storedToken: true,
        profile: _testProfile(),
      ),
    );
    await authProvider.initialize();

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: authProvider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
        initialRoute: AppRoutes.home,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Inicio'), findsOneWidget);

    final expectedRoutes = <String, String>{
      AppRoutes.login: 'Iniciar sesión',
      AppRoutes.changePassword: 'Cambiar contraseña',
      AppRoutes.profile: 'Perfil',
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

  testWidgets('SplashScreen waits for initialization without flashing Home and redirects to Login when unauthenticated', (tester) async {
    final authProvider = AuthProvider(
      repository: _StubAuthRepository(storedToken: false),
    );

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: authProvider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
      ),
    );
    // Phase 2: only Emapa.png appears in Splash (no second banner logo during Splash)
    expect(find.byKey(const Key('splash_primary_logo')), findsOneWidget);
    expect(find.byKey(const Key('login_emapa_banner')), findsNothing);
    expect(find.text('Revisión de Vehículos'), findsOneWidget);
    expect(find.text('Inicio'), findsNothing);

    // Phase 3 & 4: Hero transition to Login shows ONLY square Emapa.png emblem and login form
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login_hero_emblem')), findsOneWidget);
    expect(find.byKey(const Key('login_emapa_banner')), findsNothing);
    expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
    expect(find.text('Iniciar sesión'), findsWidgets);
  });

  testWidgets('SplashScreen redirects to Home when authenticated', (tester) async {
    final authProvider = AuthProvider(
      repository: _StubAuthRepository(
        storedToken: true,
        profile: _testProfile(mustChangePassword: false),
      ),
    );

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: authProvider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Inicio'), findsOneWidget);
  });

  testWidgets('SplashScreen redirects to ChangePassword when required without flashing Home', (tester) async {
    final completer = Completer<InspectorProfile>();
    final authProvider = AuthProvider(
      repository: _StubAuthRepository(
        storedToken: true,
        profileCompleter: completer,
      ),
    );

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: authProvider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
      ),
    );
    await tester.pump();
    expect(find.text('EP-EMAPA Ambato'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Inicio'), findsNothing);

    completer.complete(_testProfile(mustChangePassword: true));
    await tester.pumpAndSettle();
    expect(find.text('Cambiar contraseña'), findsWidgets);
  });
}
