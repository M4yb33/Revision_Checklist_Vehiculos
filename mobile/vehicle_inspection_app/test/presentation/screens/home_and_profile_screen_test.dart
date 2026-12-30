import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vehicle_inspection_app/app/routes/app_routes.dart';
import 'package:vehicle_inspection_app/core/network/api_error.dart';
import 'package:vehicle_inspection_app/core/network/api_exception.dart';
import 'package:vehicle_inspection_app/core/storage/secure_token_storage.dart';
import 'package:vehicle_inspection_app/core/sync/pending_sync_counter.dart';
import 'package:vehicle_inspection_app/core/sync/sync_queue_item.dart';
import 'package:vehicle_inspection_app/core/sync/sync_status.dart';
import 'package:vehicle_inspection_app/data/datasources/local/auth_local_datasource.dart';
import 'package:vehicle_inspection_app/database/app_database.dart';
import 'package:vehicle_inspection_app/database/daos/sync_queue_dao.dart';
import 'package:vehicle_inspection_app/domain/entities/auth_session.dart';
import 'package:vehicle_inspection_app/domain/entities/inspector_profile.dart';
import 'package:vehicle_inspection_app/domain/repositories/auth_repository.dart';
import 'package:vehicle_inspection_app/main.dart';
import 'package:vehicle_inspection_app/presentation/providers/auth_provider.dart';
import 'package:vehicle_inspection_app/presentation/providers/sync_connection_provider.dart';

String _validHomeJwt() {
  final header = base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}')).replaceAll('=', '');
  final exp = DateTime.now().toUtc().add(const Duration(hours: 8)).millisecondsSinceEpoch ~/ 1000;
  final payload = base64Url
      .encode(utf8.encode('{"sub":"0100000017","uid":1,"role":"INSPECTOR","exp":$exp}'))
      .replaceAll('=', '');
  return '$header.$payload.sig';
}

InspectorProfile _inspector({bool mustChangePassword = false}) {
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

class _FakeHomeRepository implements AuthRepository {
  _FakeHomeRepository({
    this.networkError = false,
    this.mustChangePassword = false,
  });

  bool networkError;
  final bool mustChangePassword;
  int logoutCalls = 0;

  @override
  Future<bool> hasStoredToken() async => true;

  @override
  Future<String?> getStoredToken() async => _validHomeJwt();

  @override
  Future<InspectorProfile?> getCachedProfile() async =>
      _inspector(mustChangePassword: mustChangePassword);

  @override
  Future<InspectorProfile> getCurrentProfile() async {
    if (networkError) {
      throw const ApiException(
        isNetworkError: true,
        error: ApiError(
          status: 0,
          code: 'NETWORK_ERROR',
          message: 'No se pudo establecer conexión con el servidor.',
        ),
      );
    }
    return _inspector(mustChangePassword: mustChangePassword);
  }

  @override
  Future<InspectorProfile> updateProfile({
    required String email,
    String? phone,
  }) async {
    return _inspector(mustChangePassword: mustChangePassword)
        .copyWith(email: email, phone: phone);
  }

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
  Future<void> logoutLocal() async {
    logoutCalls++;
  }
}

void main() {
  sqfliteFfiInit();

  test(
      'default AuthProvider starts unauthenticated when no JWT is stored',
      () async {
    final storage = MemoryTokenStorage();
    final provider = createDefaultAuthProvider(
      tokenStorage: storage,
      localDataSource: InMemoryAuthLocalDataSource(tokenStorage: storage),
    );
    await provider.initialize();
    expect(provider.status, AuthStatus.unauthenticated);
    expect(provider.profile, isNull);
    provider.dispose();
  });

  testWidgets(
      'HomeScreen shows shared header with global logout across Inicio, Revisiones, and Perfil tabs',
      (tester) async {
    final provider = AuthProvider(repository: _FakeHomeRepository());
    await provider.initialize();

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
        initialRoute: AppRoutes.home,
      ),
    );
    await tester.pumpAndSettle();

    // Inicio tab
    expect(find.text('Hola, Carlos Andres'), findsOneWidget);
    expect(find.byKey(const Key('home_current_date')), findsOneWidget);
    expect(find.byKey(const Key('home_header_logo')), findsOneWidget);
    expect(find.byKey(const Key('home_header_logout_button')), findsOneWidget);
    expect(
      find.byKey(const Key('home_create_inspection_button')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('home_summary_strip')), findsOneWidget);
    expect(find.byKey(const Key('global_connection_status_bar')), findsNothing);
    expect(find.textContaining('0100000017'), findsNothing);
    expect(find.textContaining('INSPECTOR'), findsNothing);
    expect(find.byKey(const Key('home_empty_inspections_state')), findsOneWidget);

    // Revisiones tab also has the shared header logout button
    expect(find.byKey(const Key('home_bottom_nav')), findsOneWidget);
    await tester.tap(find.text('Revisiones'));
    await tester.pumpAndSettle();
    expect(find.text('Mis revisiones'), findsOneWidget);
    expect(find.byKey(const Key('home_header_logout_button')), findsOneWidget);

    // Perfil tab also has the shared header logout button (and no duplicate inside body)
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile_identity_header')), findsOneWidget);
    expect(find.byKey(const Key('profile_emapa_logo')), findsOneWidget);
    expect(find.text('Revisor · EP-EMAPA Ambato'), findsOneWidget);
    expect(find.byKey(const Key('home_header_logout_button')), findsOneWidget);
    expect(find.textContaining('INSPECTOR'), findsNothing);
    expect(find.textContaining('no editable'), findsNothing);

    // Return to Inicio and verify primary "Nueva revisión" button navigates to CreateInspectionScreen
    await tester.tap(find.text('Inicio'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_create_inspection_button')));
    await tester.pumpAndSettle();
    expect(find.text('Crear revisión'), findsWidgets);
  });

  testWidgets(
      'backgrounding or interrupting app preserves active session; HTTP 401 logs out and redirects to Login',
      (tester) async {
    final repository = _FakeHomeRepository();
    final provider = AuthProvider(repository: repository);
    await provider.initialize();

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
        initialRoute: AppRoutes.home,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hola, Carlos Andres'), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(provider.status, AuthStatus.authenticated);
    expect(provider.profile, isNotNull);
    expect(repository.logoutCalls, 0);

    await provider.handleUnauthorized();
    await tester.pumpAndSettle();

    expect(provider.status, AuthStatus.unauthenticated);
    expect(provider.profile, isNull);
    expect(repository.logoutCalls, 1);
    expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
  });

  testWidgets(
      'periodic probe detects outage without logging out and shows Conexión restablecida for 2s on recovery',
      (tester) async {
    final repository = _FakeHomeRepository();
    final provider = AuthProvider(repository: repository);
    await provider.initialize();

    final syncProvider = SyncConnectionProvider(
      pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
      reconnectedDuration: const Duration(seconds: 2),
    );

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        syncConnectionProvider: syncProvider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: const Duration(seconds: 3),
        initialRoute: AppRoutes.home,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('global_connection_status_bar')), findsNothing);

    repository.networkError = true;
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(provider.status, AuthStatus.authenticated);
    expect(find.byKey(const Key('global_connection_status_bar')), findsOneWidget);
    expect(find.text('Sin conexión'), findsOneWidget);

    repository.networkError = false;
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text('Conexión restablecida'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.byKey(const Key('global_connection_status_bar')), findsNothing);
    expect(provider.status, AuthStatus.authenticated);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
      'HomeScreen shows unified status notice for offline and pending sync, and limits recent inspections to 3',
      (tester) async {
    final provider = AuthProvider(
      repository: _FakeHomeRepository(networkError: true),
    );
    await provider.initialize();
    expect(provider.status, AuthStatus.offlineLimited);

    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);

    final fiveInspections = List.generate(
      5,
      (i) => LocalInspectionSummary(
        uuid: 'uuid-$i',
        weekStartDate: '2026-12-2${i + 1}',
        status: i == 0 ? 'DRAFT' : 'COMPLETED',
        licensePlate: 'PBA-000${i + 1}',
      ),
    );

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        pendingSyncCounter: PendingSyncCounter(
          loader: () async => 2,
          draftInspectionsLoader: () async => 1,
          recentInspectionsLoader: (limit) async =>
              fiveInspections.take(limit).toList(),
        ),
        connectivityProbeInterval: null,
        initialRoute: AppRoutes.home,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(find.byKey(const Key('global_connection_status_bar')), findsOneWidget);
    expect(find.textContaining('Sin conexión'), findsOneWidget);
    expect(find.textContaining('2 pendientes'), findsOneWidget);

    expect(find.text('PBA-0001'), findsOneWidget);
    expect(find.text('PBA-0002'), findsOneWidget);
    expect(find.text('PBA-0003'), findsOneWidget);
    expect(find.text('PBA-0004'), findsNothing);
    expect(find.text('PBA-0005'), findsNothing);

    await tester.tap(find.byKey(const Key('home_view_all_inspections_button')));
    await tester.pumpAndSettle();
    expect(find.text('Mis revisiones'), findsOneWidget);
  });

  testWidgets('HomeScreen redirects away when passwordChangeRequired',
      (tester) async {
    final provider = AuthProvider(
      repository: _FakeHomeRepository(mustChangePassword: true),
    );
    await provider.initialize();

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
        initialRoute: AppRoutes.home,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cambiar contraseña'), findsOneWidget);
    expect(find.text('Hola, Carlos Andres'), findsNothing);
  });

  testWidgets(
      'ProfileScreen validates email/phone, cancels edit cleanly, saves updates, and supports logout from Perfil preserving SQLite',
      (tester) async {
    late AppDatabase appDatabase;
    late SyncQueueDao syncQueueDao;

    await tester.runAsync(() async {
      appDatabase = AppDatabase(
        factory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final db = await appDatabase.database;
      syncQueueDao = SyncQueueDao(db);
      final now = DateTime.utc(2026, 12, 28, 12, 0);
      await syncQueueDao.enqueue(
        SyncQueueItem(
          entityType: 'INSPECTION',
          entityUuid: '11111111-1111-1111-1111-111111111111',
          operation: 'CREATE',
          payload: '{"uuid":"11111111-1111-1111-1111-111111111111"}',
          createdAt: now,
          updatedAt: now,
        ),
      );
    });
    addTearDown(() async {
      await tester.runAsync(() => appDatabase.close());
    });

    final initialPending = await tester.runAsync(
      () async => (await syncQueueDao.findByStatus(SyncStatus.pending)).length,
    );

    final repository = _FakeHomeRepository();
    final provider = AuthProvider(repository: repository);
    await provider.initialize();

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        pendingSyncCounter: PendingSyncCounter(
          loader: () async => initialPending ?? 0,
        ),
        connectivityProbeInterval: null,
        initialRoute: AppRoutes.home,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();

    // Read mode assertions
    expect(find.byKey(const Key('profile_identity_header')), findsOneWidget);
    expect(find.byKey(const Key('profile_emapa_logo')), findsOneWidget);
    expect(find.byKey(const Key('profile_identification_block')), findsOneWidget);
    expect(find.text('Carlos Andres Mendoza Paredes'), findsOneWidget);
    expect(find.text('0100000017'), findsOneWidget);
    expect(find.text('Revisor · EP-EMAPA Ambato'), findsOneWidget);
    expect(find.textContaining('INSPECTOR'), findsNothing);

    // Enter edit mode -> identity header remains visible
    await tester.tap(find.byKey(const Key('profile_edit_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile_identity_header')), findsOneWidget);

    // Invalid email & phone trigger validation errors
    await tester.enterText(
      find.byKey(const Key('profile_email_field')),
      'correo-invalido',
    );
    await tester.enterText(
      find.byKey(const Key('profile_phone_field')),
      'abc',
    );
    final saveButton = find.byKey(const Key('profile_save_button'));
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(find.text('Ingresa un correo electrónico válido.'), findsOneWidget);
    expect(
      find.textContaining('El teléfono solo puede incluir dígitos'),
      findsOneWidget,
    );

    // Cancel edit restores original values and exits edit mode
    final cancelButton = find.byKey(const Key('profile_cancel_edit_button'));
    await tester.ensureVisible(cancelButton);
    await tester.tap(cancelButton);
    await tester.pumpAndSettle();
    expect(find.text('inspector1@empresa.local'), findsOneWidget);
    expect(find.byKey(const Key('profile_edit_button')), findsOneWidget);

    // Re-enter edit mode, enter valid email & phone, and save
    await tester.tap(find.byKey(const Key('profile_edit_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('profile_email_field')),
      'nuevo@emapa.gob.ec',
    );
    await tester.enterText(
      find.byKey(const Key('profile_phone_field')),
      '0991234567',
    );
    await tester.ensureVisible(find.byKey(const Key('profile_save_button')));
    await tester.tap(find.byKey(const Key('profile_save_button')));
    await tester.pumpAndSettle();

    expect(
      find.text('Datos de contacto actualizados correctamente.'),
      findsOneWidget,
    );
    expect(provider.profile?.email, 'nuevo@emapa.gob.ec');
    expect(provider.profile?.phone, '0991234567');

    // Logout directly from Perfil shared header warns about pending sync_queue & preserves SQLite
    await tester.tap(find.byKey(const Key('home_header_logout_button')));
    await tester.pumpAndSettle();

    expect(find.textContaining('1 operación pendiente'), findsOneWidget);
    expect(
      find.textContaining('se conservarán en el dispositivo'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('profile_confirm_logout_button')));
    await tester.pumpAndSettle();

    expect(repository.logoutCalls, 1);
    expect(provider.status, AuthStatus.unauthenticated);
    expect(find.byKey(const Key('login_submit_button')), findsOneWidget);

    final pendingAfterLogout = await tester.runAsync(
      () => syncQueueDao.findByStatus(SyncStatus.pending),
    );
    expect(pendingAfterLogout, hasLength(1));
  });

  testWidgets('logout works from Revisiones shared header', (tester) async {
    final repo = _FakeHomeRepository();
    final provider = AuthProvider(repository: repo);
    await provider.initialize();

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
        initialRoute: AppRoutes.home,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Revisiones'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_header_logout_button')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('¿Deseas cerrar tu sesión en este dispositivo?'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('profile_confirm_logout_button')));
    await tester.pumpAndSettle();
    expect(repo.logoutCalls, 1);
    expect(provider.status, AuthStatus.unauthenticated);
  });

  testWidgets('logout works from Inicio shared header with cancel and confirm',
      (tester) async {
    final repo = _FakeHomeRepository();
    final provider = AuthProvider(repository: repo);
    await provider.initialize();

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
        initialRoute: AppRoutes.home,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('home_header_logout_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cancel_logout_button')));
    await tester.pumpAndSettle();
    expect(repo.logoutCalls, 0);
    expect(provider.status, AuthStatus.authenticated);

    await tester.tap(find.byKey(const Key('home_header_logout_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile_confirm_logout_button')));
    await tester.pumpAndSettle();
    expect(repo.logoutCalls, 1);
    expect(provider.status, AuthStatus.unauthenticated);
  });
}
