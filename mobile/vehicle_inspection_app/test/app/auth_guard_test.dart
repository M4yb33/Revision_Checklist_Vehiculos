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

InspectorProfile _validInspector() {
  return const InspectorProfile(
    id: 2,
    identification: '0100000025',
    firstName: 'María Fernanda',
    lastName: 'Salazar Vera',
    email: 'inspector2@empresa.local',
    phone: '0994445566',
    role: 'INSPECTOR',
    active: true,
    mustChangePassword: false,
  );
}

class _AuthFlowRepository implements AuthRepository {
  bool simulateNetworkError = false;
  int logoutCalls = 0;

  @override
  Future<bool> hasStoredToken() async => false;

  @override
  Future<InspectorProfile?> getCachedProfile() async => null;

  @override
  Future<InspectorProfile> getCurrentProfile() async {
    if (simulateNetworkError) {
      throw const ApiException(
        isNetworkError: true,
        error: ApiError(
          status: 0,
          code: 'NETWORK_ERROR',
          message: 'No se pudo establecer conexión con el servidor.',
        ),
      );
    }
    return _validInspector();
  }

  @override
  Future<AuthSession> login({
    required String identification,
    required String password,
  }) async {
    return AuthSession(
      profile: _validInspector(),
      status: AuthSessionStatus.authenticated,
      expiresInSeconds: 43200,
    );
  }

  @override
  Future<InspectorProfile> updateProfile({
    required String email,
    String? phone,
  }) async =>
      _validInspector().copyWith(email: email, phone: phone);

  @override
  Future<AuthSession> changePassword({
    required String currentPassword,
    required String newPassword,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> logoutLocal() async {
    logoutCalls++;
  }
}

void main() {
  testWidgets('cold start without session lands on Login and never shows Hola, Revisor',
      (tester) async {
    final provider = createDefaultAuthProvider();

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
      ),
    );
    await tester.pumpAndSettle();

    expect(provider.status, AuthStatus.unauthenticated);
    expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
    expect(find.textContaining('Hola, Revisor'), findsNothing);
    provider.dispose();
  });

  testWidgets('direct access to /home without session is blocked and redirects to Login',
      (tester) async {
    final provider = createDefaultAuthProvider();

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
        initialRoute: AppRoutes.home,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
    expect(find.textContaining('Hola,'), findsNothing);
    expect(find.byKey(const Key('home_create_inspection_button')), findsNothing);
    provider.dispose();
  });

  testWidgets('direct access to /inspections (Revisiones) without session is blocked',
      (tester) async {
    final provider = createDefaultAuthProvider();

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
        initialRoute: AppRoutes.myInspections,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
    expect(find.text('Mis revisiones'), findsNothing);
    provider.dispose();
  });

  testWidgets('direct access to /profile (Perfil) without session is blocked',
      (tester) async {
    final provider = createDefaultAuthProvider();

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
        initialRoute: AppRoutes.profile,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
    expect(find.text('DATOS DE CONTACTO'), findsNothing);
    provider.dispose();
  });

  testWidgets(
      'full lifecycle: login -> Home -> background preserves -> network error preserves -> 401 logs out -> new process requires Login',
      (tester) async {
    final repo = _AuthFlowRepository();
    final provider = AuthProvider(repository: repo, strictSession: true);

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
        initialRoute: AppRoutes.login,
      ),
    );
    await tester.pumpAndSettle();

    // 1. Login succeeds -> Home appears
    await tester.enterText(
      find.byKey(const Key('login_identification_field')),
      '0100000025',
    );
    await tester.enterText(
      find.byKey(const Key('login_password_field')),
      'Revisor456*',
    );
    await tester.tap(find.byKey(const Key('login_submit_button')));
    await tester.pumpAndSettle();

    expect(provider.isAuthenticated, isTrue);
    expect(find.text('Hola, María Fernanda'), findsOneWidget);

    // 2. Background -> resumed preserves active session
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(provider.isAuthenticated, isTrue);
    expect(find.text('Hola, María Fernanda'), findsOneWidget);

    // 3. Network error preserves active session
    repo.simulateNetworkError = true;
    final refreshed = await provider.refreshProfile();
    await tester.pumpAndSettle();
    expect(refreshed, isFalse);
    expect(provider.isAuthenticated, isTrue);
    expect(find.text('Hola, María Fernanda'), findsOneWidget);

    // 4. HTTP 401 clears session and redirects to Login
    await provider.handleUnauthorized();
    await tester.pumpAndSettle();
    expect(provider.isAuthenticated, isFalse);
    expect(provider.status, AuthStatus.unauthenticated);
    expect(find.byKey(const Key('login_submit_button')), findsOneWidget);

    // 5. Pushing /home while unauthenticated is blocked by AuthGuard
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.pushNamed(AppRoutes.home);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
    expect(find.textContaining('Hola,'), findsNothing);

    // 6. Restarting Flutter process (new default AuthProvider) starts unauthenticated
    final restartedProvider = createDefaultAuthProvider();
    expect(restartedProvider.status, AuthStatus.unauthenticated);
    expect(restartedProvider.isAuthenticated, isFalse);
    restartedProvider.dispose();
  });
}
