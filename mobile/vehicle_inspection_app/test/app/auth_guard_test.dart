import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vehicle_inspection_app/app/routes/app_routes.dart';
import 'package:vehicle_inspection_app/core/network/api_error.dart';
import 'package:vehicle_inspection_app/core/network/api_exception.dart';
import 'package:vehicle_inspection_app/core/storage/secure_token_storage.dart';
import 'package:vehicle_inspection_app/core/sync/pending_sync_counter.dart';
import 'package:vehicle_inspection_app/data/datasources/local/auth_local_datasource.dart';
import 'package:vehicle_inspection_app/domain/entities/auth_session.dart';
import 'package:vehicle_inspection_app/domain/entities/inspector_profile.dart';
import 'package:vehicle_inspection_app/domain/repositories/auth_repository.dart';
import 'package:vehicle_inspection_app/main.dart';
import 'package:vehicle_inspection_app/presentation/providers/auth_provider.dart';

String _buildTestJwt(DateTime expiresAtUtc) {
  final header = base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}')).replaceAll('=', '');
  final exp = expiresAtUtc.toUtc().millisecondsSinceEpoch ~/ 1000;
  final payload = base64Url
      .encode(utf8.encode('{"sub":"0100000025","uid":2,"role":"INSPECTOR","exp":$exp}'))
      .replaceAll('=', '');
  return '$header.$payload.sig';
}

InspectorProfile _validInspector({bool mustChangePassword = false}) {
  return InspectorProfile(
    id: 2,
    identification: '0100000025',
    firstName: 'María Fernanda',
    lastName: 'Salazar Vera',
    email: 'inspector2@empresa.local',
    phone: '0994445566',
    role: 'INSPECTOR',
    active: true,
    mustChangePassword: mustChangePassword,
  );
}

class _AuthFlowRepository implements AuthRepository {
  bool simulateNetworkError = false;
  String? storedJwt;
  InspectorProfile? cachedProfile;
  InspectorProfile? remoteProfile;
  int logoutCalls = 0;

  @override
  Future<bool> hasStoredToken() async => storedJwt != null;

  @override
  Future<String?> getStoredToken() async => storedJwt;

  @override
  Future<InspectorProfile?> getCachedProfile() async => cachedProfile;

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
    return remoteProfile ?? _validInspector();
  }

  @override
  Future<AuthSession> login({
    required String identification,
    required String password,
  }) async {
    final profile = remoteProfile ?? _validInspector();
    storedJwt = _buildTestJwt(DateTime.now().toUtc().add(const Duration(hours: 12)));
    cachedProfile = profile;
    return AuthSession(
      profile: profile,
      status: profile.mustChangePassword
          ? AuthSessionStatus.passwordChangeRequired
          : AuthSessionStatus.authenticated,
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
    storedJwt = null;
    cachedProfile = null;
  }
}

AuthProvider _createIsolatedDefaultProvider() {
  final storage = MemoryTokenStorage();
  return createDefaultAuthProvider(
    tokenStorage: storage,
    localDataSource: InMemoryAuthLocalDataSource(tokenStorage: storage),
  );
}

void main() {
  testWidgets('cold start without session lands on Login and never shows Hola, Revisor',
      (tester) async {
    final provider = _createIsolatedDefaultProvider();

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
    final provider = _createIsolatedDefaultProvider();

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
    final provider = _createIsolatedDefaultProvider();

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
    final provider = _createIsolatedDefaultProvider();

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

    // 6. Restarting Flutter process (new default AuthProvider) starts unauthenticated until restoration
    final restartedProvider = createDefaultAuthProvider();
    expect(restartedProvider.status, AuthStatus.initial);
    expect(restartedProvider.isAuthenticated, isFalse);
    restartedProvider.dispose();
  });

  testWidgets('reopening app with valid JWT online restores Home via Splash without Login',
      (tester) async {
    final repo = _AuthFlowRepository()
      ..storedJwt = _buildTestJwt(DateTime.now().toUtc().add(const Duration(hours: 8)))
      ..cachedProfile = _validInspector();
    final provider = AuthProvider(repository: repo);

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
      ),
    );
    await tester.pumpAndSettle();

    expect(provider.status, AuthStatus.authenticated);
    expect(find.text('Hola, María Fernanda'), findsOneWidget);
    expect(find.byKey(const Key('login_submit_button')), findsNothing);
    provider.dispose();
  });

  testWidgets(
      'reopening app offline with valid JWT and cached profile enters offlineLimited and reads local pending count',
      (tester) async {
    final repo = _AuthFlowRepository()
      ..storedJwt = _buildTestJwt(DateTime.now().toUtc().add(const Duration(hours: 8)))
      ..cachedProfile = _validInspector()
      ..simulateNetworkError = true;
    final provider = AuthProvider(repository: repo);

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 3),
        connectivityProbeInterval: null,
      ),
    );
    await tester.pumpAndSettle();

    expect(provider.status, AuthStatus.offlineLimited);
    expect(provider.isAuthenticated, isTrue);
    expect(find.text('Hola, María Fernanda'), findsOneWidget);
    expect(find.textContaining('3'), findsWidgets);
    expect(find.byKey(const Key('login_submit_button')), findsNothing);
    provider.dispose();
  });

  testWidgets('reopening app offline with expired JWT deletes token and redirects to Login',
      (tester) async {
    final repo = _AuthFlowRepository()
      ..storedJwt = _buildTestJwt(DateTime.now().toUtc().subtract(const Duration(minutes: 10)))
      ..cachedProfile = _validInspector()
      ..simulateNetworkError = true;
    final provider = AuthProvider(repository: repo);

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 2),
        connectivityProbeInterval: null,
      ),
    );
    await tester.pumpAndSettle();

    expect(provider.status, AuthStatus.unauthenticated);
    expect(repo.logoutCalls, 1);
    expect(repo.storedJwt, isNull);
    expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
    expect(find.textContaining('Hola,'), findsNothing);
    provider.dispose();
  });

  testWidgets('reopening app with valid JWT and mustChangePassword=true redirects to ChangePassword',
      (tester) async {
    final repo = _AuthFlowRepository()
      ..storedJwt = _buildTestJwt(DateTime.now().toUtc().add(const Duration(hours: 8)))
      ..remoteProfile = _validInspector(mustChangePassword: true);
    final provider = AuthProvider(repository: repo);

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
      ),
    );
    await tester.pumpAndSettle();

    expect(provider.status, AuthStatus.passwordChangeRequired);
    expect(find.byKey(const Key('change_password_submit_button')), findsOneWidget);
    expect(find.textContaining('Hola,'), findsNothing);
    provider.dispose();
  });
}
