import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vehicle_inspection_app/app/routes/app_routes.dart';
import 'package:vehicle_inspection_app/core/network/api_error.dart';
import 'package:vehicle_inspection_app/core/network/api_exception.dart';
import 'package:vehicle_inspection_app/core/sync/pending_sync_counter.dart';
import 'package:vehicle_inspection_app/domain/entities/auth_session.dart';
import 'package:vehicle_inspection_app/domain/entities/inspector_profile.dart';
import 'package:vehicle_inspection_app/domain/repositories/auth_repository.dart';
import 'package:vehicle_inspection_app/main.dart';
import 'package:vehicle_inspection_app/presentation/providers/auth_provider.dart';

InspectorProfile _sampleProfile({bool mustChangePassword = false}) {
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

class _FakeLoginRepository implements AuthRepository {
  Future<AuthSession> Function(String identification, String password)? onLogin;
  int loginCalls = 0;

  @override
  Future<AuthSession> login({
    required String identification,
    required String password,
  }) async {
    loginCalls++;
    if (onLogin != null) {
      return onLogin!(identification, password);
    }
    final profile = _sampleProfile();
    return AuthSession(
      profile: profile,
      status: AuthSessionStatus.authenticated,
      expiresInSeconds: 43200,
    );
  }

  @override
  Future<AuthSession> changePassword({
    required String currentPassword,
    required String newPassword,
  }) =>
      throw UnimplementedError();

  @override
  Future<InspectorProfile?> getCachedProfile() async => null;

  @override
  Future<InspectorProfile> getCurrentProfile() => throw UnimplementedError();

  @override
  Future<InspectorProfile> updateProfile({
    required String email,
    String? phone,
  }) =>
      throw UnimplementedError();

  @override
  Future<bool> hasStoredToken() async => false;

  @override
  Future<String?> getStoredToken() async => null;

  @override
  Future<void> logoutLocal() async {}
}

void main() {
  Widget buildApp(AuthProvider authProvider) {
    return VehicleInspectionApp(
      authProvider: authProvider,
      pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
      initialRoute: AppRoutes.login,
    );
  }

  testWidgets('validates invalid cedula and empty password before calling login', (tester) async {
    final repository = _FakeLoginRepository();
    final authProvider = AuthProvider(repository: repository);

    await tester.pumpWidget(buildApp(authProvider));

    await tester.enterText(
      find.byKey(const Key('login_identification_field')),
      '0100000018',
    );
    final submitButton = find.byKey(const Key('login_submit_button'));
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(find.text('La cédula ingresada no es válida.'), findsOneWidget);
    expect(find.text('Ingresa tu contraseña.'), findsOneWidget);
    expect(repository.loginCalls, 0);
  });

  testWidgets('shows loading indicator, prevents duplicate submissions, and navigates to Home on success', (tester) async {
    final completer = Completer<AuthSession>();
    final repository = _FakeLoginRepository()
      ..onLogin = (_, _) => completer.future;
    final authProvider = AuthProvider(repository: repository);

    await tester.pumpWidget(buildApp(authProvider));

    await tester.enterText(
      find.byKey(const Key('login_identification_field')),
      '0100000017',
    );
    await tester.enterText(
      find.byKey(const Key('login_password_field')),
      'Revisor123*',
    );

    final submitButton = find.byKey(const Key('login_submit_button'));
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pump();

    expect(find.text('Verificando…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Second tap while busy must be ignored.
    await tester.tap(submitButton);
    await tester.pump();
    expect(repository.loginCalls, 1);

    completer.complete(
      AuthSession(
        profile: _sampleProfile(mustChangePassword: false),
        status: AuthSessionStatus.authenticated,
        expiresInSeconds: 43200,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hola, Carlos Andres'), findsOneWidget);
  });

  testWidgets('navigates to ChangePasswordScreen when login returns mustChangePassword = true', (tester) async {
    final repository = _FakeLoginRepository()
      ..onLogin = (_, _) async => AuthSession(
            profile: _sampleProfile(mustChangePassword: true),
            status: AuthSessionStatus.passwordChangeRequired,
            expiresInSeconds: 43200,
          );
    final authProvider = AuthProvider(repository: repository);

    await tester.pumpWidget(buildApp(authProvider));

    await tester.enterText(
      find.byKey(const Key('login_identification_field')),
      '0100000017',
    );
    await tester.enterText(
      find.byKey(const Key('login_password_field')),
      'TempPass123',
    );
    final submitButton = find.byKey(const Key('login_submit_button'));
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(find.text('Cambiar contraseña'), findsOneWidget);
  });

  testWidgets('starts empty without preloaded credentials and differentiates auth vs network errors', (tester) async {
    final repository = _FakeLoginRepository()
      ..onLogin = (_, _) async {
        throw const ApiException(
          error: ApiError(
            status: 401,
            code: 'UNAUTHORIZED',
            message: 'Credenciales inválidas.',
          ),
        );
      };
    final authProvider = AuthProvider(repository: repository);

    await tester.pumpWidget(buildApp(authProvider));

    expect(find.byKey(const Key('login_hero_emblem')), findsOneWidget);
    expect(find.byKey(const Key('login_emapa_banner')), findsNothing);
    expect(find.textContaining('0100000017'), findsNothing);
    expect(find.text('Ingresa tu cédula'), findsOneWidget);
    expect(find.text('Ingresa tu contraseña'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('login_identification_field')),
      '0100000017',
    );
    await tester.enterText(
      find.byKey(const Key('login_password_field')),
      'ClaveIncorrecta',
    );
    final submitButton = find.byKey(const Key('login_submit_button'));
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();
    expect(find.text('Credenciales inválidas.'), findsOneWidget);

    // Network connectivity error is clearly differentiated from invalid credentials
    repository.onLogin = (_, _) async {
      throw const ApiException(
        isNetworkError: true,
        error: ApiError(
          status: 0,
          code: 'NETWORK_ERROR',
          message:
              'No se pudo establecer conexión con el servidor. Verifica tu red o la dirección del servidor.',
        ),
      );
    };
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('No se pudo establecer conexión con el servidor'),
      findsOneWidget,
    );
  });

  testWidgets('renders cleanly on compact portrait and landscape viewports without overflow', (tester) async {
    final authProvider = AuthProvider(repository: _FakeLoginRepository());

    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Compact portrait (small phone)
    tester.view.physicalSize = const Size(360, 640);
    await tester.pumpWidget(buildApp(authProvider));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Compact landscape
    tester.view.physicalSize = const Size(800, 400);
    await tester.pumpWidget(buildApp(authProvider));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
