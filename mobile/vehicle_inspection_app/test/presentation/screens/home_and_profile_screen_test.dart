import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vehicle_inspection_app/app/routes/app_routes.dart';
import 'package:vehicle_inspection_app/core/network/api_error.dart';
import 'package:vehicle_inspection_app/core/network/api_exception.dart';
import 'package:vehicle_inspection_app/core/sync/pending_sync_counter.dart';
import 'package:vehicle_inspection_app/core/sync/sync_queue_item.dart';
import 'package:vehicle_inspection_app/core/sync/sync_status.dart';
import 'package:vehicle_inspection_app/database/app_database.dart';
import 'package:vehicle_inspection_app/database/daos/sync_queue_dao.dart';
import 'package:vehicle_inspection_app/domain/entities/auth_session.dart';
import 'package:vehicle_inspection_app/domain/entities/inspector_profile.dart';
import 'package:vehicle_inspection_app/domain/repositories/auth_repository.dart';
import 'package:vehicle_inspection_app/main.dart';
import 'package:vehicle_inspection_app/presentation/providers/auth_provider.dart';
import 'package:vehicle_inspection_app/presentation/providers/sync_connection_provider.dart';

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

  testWidgets(
      'HomeScreen hides global status bar when online with 0 pending, and navigates via bottom nav and + FAB',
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

    expect(find.text('Hola, Carlos Andres'), findsOneWidget);
    expect(find.text('REVISIÓN DE VEHÍCULOS'), findsNothing);
    expect(find.text('Bienvenido'), findsNothing);
    expect(find.text('En línea'), findsNothing);
    expect(find.byKey(const Key('global_connection_status_bar')), findsNothing);
    expect(find.textContaining('0100000017'), findsNothing);
    expect(find.byKey(const Key('home_empty_inspections_state')), findsOneWidget);

    // Bottom navigation switches to Revisiones and Perfil tabs.
    expect(find.byKey(const Key('home_bottom_nav')), findsOneWidget);
    await tester.tap(find.text('Revisiones'));
    await tester.pumpAndSettle();
    expect(find.text('Mis revisiones'), findsOneWidget);

    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    expect(find.text('Perfil del revisor'), findsOneWidget);
    expect(find.byKey(const Key('global_connection_status_bar')), findsNothing);
    expect(find.textContaining('INSPECTOR'), findsNothing);

    // Return to Inicio and verify + FAB navigates to CreateInspectionScreen.
    await tester.tap(find.text('Inicio'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_create_inspection_fab')));
    await tester.pumpAndSettle();
    expect(find.text('Crear revisión'), findsWidgets);
  });

  testWidgets(
      'AppLifecycleState.inactive and brief background (<5 min) keep session; >=5 min background logs out',
      (tester) async {
    var currentTime = DateTime(2026, 12, 28, 12, 0, 0);
    final repository = _FakeHomeRepository();
    final provider = AuthProvider(repository: repository);
    await provider.initialize();

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
        sessionTimeout: const Duration(minutes: 5),
        clock: () => currentTime,
        initialRoute: AppRoutes.home,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hola, Carlos Andres'), findsOneWidget);

    // 1. inactive must NOT log out
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(provider.status, AuthStatus.authenticated);
    expect(repository.logoutCalls, 0);

    // 2. paused for 4m 59s -> resumed keeps session
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    currentTime = currentTime.add(const Duration(minutes: 4, seconds: 59));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(provider.status, AuthStatus.authenticated);
    expect(repository.logoutCalls, 0);

    // 3. paused for 5m 00s -> resumed logs out and redirects to Login
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    currentTime = currentTime.add(const Duration(minutes: 5));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(provider.status, AuthStatus.unauthenticated);
    expect(provider.profile, isNull);
    expect(repository.logoutCalls, 1);
    expect(find.text('Iniciar sesión'), findsWidgets);
  });

  testWidgets('5 minutes of foreground inactivity logs out and redirects to Login',
      (tester) async {
    final repository = _FakeHomeRepository();
    final provider = AuthProvider(repository: repository);
    await provider.initialize();

    await tester.pumpWidget(
      VehicleInspectionApp(
        authProvider: provider,
        pendingSyncCounter: PendingSyncCounter(loader: () async => 0),
        connectivityProbeInterval: null,
        sessionTimeout: const Duration(minutes: 5),
        initialRoute: AppRoutes.home,
      ),
    );
    await tester.pumpAndSettle();
    expect(provider.status, AuthStatus.authenticated);

    // Advance 4 minutes -> still authenticated
    await tester.pump(const Duration(minutes: 4));
    expect(provider.status, AuthStatus.authenticated);

    // User tap resets inactivity timer
    await tester.tap(find.text('Hola, Carlos Andres'));
    await tester.pump(const Duration(minutes: 4));
    expect(provider.status, AuthStatus.authenticated);

    // Remaining 1 minute passes without interaction -> session expires
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(provider.status, AuthStatus.unauthenticated);
    expect(repository.logoutCalls, 1);
    expect(find.text('Iniciar sesión'), findsWidgets);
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

    // Backend goes down -> next probe detects it within 3s, session stays alive
    repository.networkError = true;
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(provider.status, AuthStatus.authenticated);
    expect(find.byKey(const Key('global_connection_status_bar')), findsOneWidget);
    expect(find.text('Sin conexión'), findsOneWidget);

    // Backend returns -> shows "Conexión restablecida" for 2s, then hides
    repository.networkError = false;
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text('Conexión restablecida'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.byKey(const Key('global_connection_status_bar')), findsNothing);
    expect(provider.status, AuthStatus.authenticated);

    // Unmount widget cleanly so periodic timer is cancelled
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
          recentInspectionsLoader: (limit) async =>
              fiveInspections.take(limit).toList(),
        ),
        connectivityProbeInterval: null,
        initialRoute: AppRoutes.home,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Single global top status bar mentioning both offline and 2 pending without duplication
    expect(find.byKey(const Key('global_connection_status_bar')), findsOneWidget);
    expect(find.textContaining('Sin conexión'), findsOneWidget);
    expect(find.textContaining('2 pendientes'), findsOneWidget);

    // At most 3 recent inspections shown on Home
    expect(find.text('PBA-0001'), findsOneWidget);
    expect(find.text('PBA-0002'), findsOneWidget);
    expect(find.text('PBA-0003'), findsOneWidget);
    expect(find.text('PBA-0004'), findsNothing);
    expect(find.text('PBA-0005'), findsNothing);

    // Ver todas navigates to Revisiones tab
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
      'ProfileScreen displays inspector details, warns about pending sync_queue items, and preserves SQLite on logout',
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
        initialRoute: AppRoutes.profile,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Carlos Andres Mendoza Paredes'), findsOneWidget);
    expect(find.text('0100000017'), findsOneWidget);
    expect(find.text('Revisor · EP-EMAPA Ambato'), findsOneWidget);
    expect(find.textContaining('INSPECTOR'), findsNothing);

    // Edit email and phone and save
    await tester.enterText(
      find.byKey(const Key('profile_email_field')),
      'nuevo@emapa.gob.ec',
    );
    await tester.enterText(
      find.byKey(const Key('profile_phone_field')),
      '0991234567',
    );
    final saveButton = find.byKey(const Key('profile_save_button'));
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(
      find.text('Datos de contacto actualizados correctamente.'),
      findsOneWidget,
    );
    expect(provider.profile?.email, 'nuevo@emapa.gob.ec');
    expect(provider.profile?.phone, '0991234567');

    await tester.ensureVisible(find.byKey(const Key('profile_logout_button')));
    await tester.tap(find.byKey(const Key('profile_logout_button')));
    await tester.pumpAndSettle();

    expect(find.textContaining('1 operación pendiente'), findsOneWidget);
    expect(find.textContaining('se conservarán en el dispositivo'), findsOneWidget);

    await tester.tap(find.byKey(const Key('profile_confirm_logout_button')));
    await tester.pumpAndSettle();

    expect(repository.logoutCalls, 1);
    expect(provider.status, AuthStatus.unauthenticated);
    expect(find.text('Iniciar sesión'), findsWidgets);

    // SQLite sync_queue pending item must remain intact after logout.
    final pendingAfterLogout = await tester.runAsync(
      () => syncQueueDao.findByStatus(SyncStatus.pending),
    );
    expect(pendingAfterLogout, hasLength(1));
  });
}
