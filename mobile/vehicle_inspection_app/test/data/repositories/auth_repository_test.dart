import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vehicle_inspection_app/core/network/api_client.dart';
import 'package:vehicle_inspection_app/core/network/api_exception.dart';
import 'package:vehicle_inspection_app/core/storage/secure_token_storage.dart';
import 'package:vehicle_inspection_app/core/sync/sync_queue_item.dart';
import 'package:vehicle_inspection_app/core/sync/sync_status.dart';
import 'package:vehicle_inspection_app/data/datasources/local/auth_local_datasource.dart';
import 'package:vehicle_inspection_app/data/datasources/remote/auth_remote_datasource.dart';
import 'package:vehicle_inspection_app/data/repositories/auth_repository_impl.dart';
import 'package:vehicle_inspection_app/database/app_database.dart';
import 'package:vehicle_inspection_app/database/daos/sync_queue_dao.dart';
import 'package:vehicle_inspection_app/database/tables/db_tables.dart';
import 'package:vehicle_inspection_app/domain/entities/auth_session.dart';

class _InMemoryTokenStorage implements TokenStorage {
  String? _token;

  @override
  Future<void> saveToken(String token) async {
    _token = token;
  }

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> deleteToken() async {
    _token = null;
  }

  @override
  Future<bool> hasToken() async => _token != null && _token!.isNotEmpty;
}

class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter(this._handler);

  final ResponseBody Function(RequestOptions options) _handler;
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(int statusCode, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

Map<String, dynamic> _profileJson({
  bool mustChangePassword = false,
  String email = 'inspector1@empresa.local',
}) {
  return <String, dynamic>{
    'id': 1,
    'identification': '0100000017',
    'firstName': 'Carlos Andres',
    'lastName': 'Mendoza Paredes',
    'email': email,
    'phone': '0991112233',
    'role': 'INSPECTOR',
    'active': true,
    'mustChangePassword': mustChangePassword,
  };
}

void main() {
  sqfliteFfiInit();

  late _InMemoryTokenStorage tokenStorage;
  late AuthLocalDataSourceImpl localDataSource;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tokenStorage = _InMemoryTokenStorage();
    localDataSource = AuthLocalDataSourceImpl(tokenStorage: tokenStorage);
  });

  AuthRepositoryImpl buildRepository(
    _FakeHttpClientAdapter adapter, {
    DateTime? fixedNow,
  }) {
    final apiClient = ApiClient(tokenStorage: tokenStorage);
    apiClient.dio.httpClientAdapter = adapter;
    final remoteDataSource = AuthRemoteDataSourceImpl(apiClient: apiClient);
    return AuthRepositoryImpl(
      remoteDataSource: remoteDataSource,
      localDataSource: localDataSource,
      clock: fixedNow != null ? () => fixedNow : null,
    );
  }

  test('login persists JWT in TokenStorage and non-sensitive profile in SharedPreferences', () async {
    final fixedNow = DateTime.utc(2026, 12, 28, 12, 0, 0);
    final adapter = _FakeHttpClientAdapter(
      (_) => _jsonResponse(200, {
        'accessToken': 'initial-jwt-token',
        'tokenType': 'Bearer',
        'expiresIn': 43200,
        'user': _profileJson(mustChangePassword: true),
      }),
    );
    final repository = buildRepository(adapter, fixedNow: fixedNow);

    final session = await repository.login(
      identification: '0100000017',
      password: 'TempPassword1',
    );

    expect(session.status, AuthSessionStatus.passwordChangeRequired);
    expect(session.requiresPasswordChange, isTrue);
    expect(session.expiresInSeconds, 43200);
    expect(session.expiresAt, DateTime.utc(2026, 12, 29, 0, 0, 0));
    expect(await tokenStorage.readToken(), 'initial-jwt-token');
    expect(await repository.hasStoredToken(), isTrue);

    final cachedProfile = await repository.getCachedProfile();
    expect(cachedProfile, isNotNull);
    expect(cachedProfile!.mustChangePassword, isTrue);

    // Ensure neither password nor JWT is stored in SharedPreferences.
    final prefs = await SharedPreferences.getInstance();
    final rawProfile = prefs.getString(AuthLocalDataSourceImpl.cachedProfileKey)!;
    expect(rawProfile, isNot(contains('initial-jwt-token')));
    expect(rawProfile, isNot(contains('TempPassword1')));
  });

  test('getCurrentProfile sends Bearer token and refreshes cached profile', () async {
    await tokenStorage.saveToken('active-jwt-token');
    final adapter = _FakeHttpClientAdapter(
      (_) => _jsonResponse(
        200,
        _profileJson(email: 'actualizado@empresa.local'),
      ),
    );
    final repository = buildRepository(adapter);

    final profile = await repository.getCurrentProfile();

    expect(adapter.requests.single.headers['Authorization'], 'Bearer active-jwt-token');
    expect(profile.email, 'actualizado@empresa.local');
    expect((await repository.getCachedProfile())?.email, 'actualizado@empresa.local');
  });

  test('changePassword replaces previous JWT and updates mustChangePassword to false', () async {
    await tokenStorage.saveToken('temporary-jwt-token');
    final adapter = _FakeHttpClientAdapter(
      (_) => _jsonResponse(200, {
        'accessToken': 'refreshed-jwt-token',
        'tokenType': 'Bearer',
        'expiresIn': 43200,
        'user': _profileJson(mustChangePassword: false),
      }),
    );
    final repository = buildRepository(adapter);

    final session = await repository.changePassword(
      currentPassword: 'TempPassword1',
      newPassword: 'NewSecurePassword2',
    );

    expect(adapter.requests.single.headers['Authorization'], 'Bearer temporary-jwt-token');
    expect(session.status, AuthSessionStatus.authenticated);
    expect(session.requiresPasswordChange, isFalse);
    expect(await tokenStorage.readToken(), 'refreshed-jwt-token');
    expect((await repository.getCachedProfile())?.mustChangePassword, isFalse);
  });

  test('changePassword keeps session intact on HTTP 400 INVALID_CURRENT_PASSWORD', () async {
    final loginAdapter = _FakeHttpClientAdapter(
      (_) => _jsonResponse(200, {
        'accessToken': 'temporary-jwt-token',
        'tokenType': 'Bearer',
        'expiresIn': 43200,
        'user': _profileJson(mustChangePassword: true),
      }),
    );
    await buildRepository(loginAdapter).login(
      identification: '0100000017',
      password: 'TempPassword1',
    );

    final errorAdapter = _FakeHttpClientAdapter(
      (_) => _jsonResponse(400, {
        'status': 400,
        'code': 'INVALID_CURRENT_PASSWORD',
        'message': 'La contraseña actual es incorrecta.',
      }),
    );
    final repository = buildRepository(errorAdapter);

    await expectLater(
      repository.changePassword(
        currentPassword: 'WrongPassword1',
        newPassword: 'NewSecurePassword2',
      ),
      throwsA(
        isA<ApiException>()
            .having((e) => e.status, 'status', 400)
            .having((e) => e.code, 'code', 'INVALID_CURRENT_PASSWORD'),
      ),
    );

    expect(await tokenStorage.readToken(), 'temporary-jwt-token');
    expect((await repository.getCachedProfile())?.mustChangePassword, isTrue);
  });

  test('HTTP 403 PASSWORD_CHANGE_REQUIRED keeps token and flags cached profile', () async {
    final loginAdapter = _FakeHttpClientAdapter(
      (_) => _jsonResponse(200, {
        'accessToken': 'jwt-token',
        'tokenType': 'Bearer',
        'expiresIn': 43200,
        'user': _profileJson(mustChangePassword: false),
      }),
    );
    await buildRepository(loginAdapter).login(
      identification: '0100000017',
      password: 'Password1',
    );

    final blockedAdapter = _FakeHttpClientAdapter(
      (_) => _jsonResponse(403, {
        'status': 403,
        'code': 'PASSWORD_CHANGE_REQUIRED',
        'message': 'Debes cambiar tu contraseña temporal antes de continuar.',
      }),
    );
    final repository = buildRepository(blockedAdapter);

    await expectLater(
      repository.getCurrentProfile(),
      throwsA(
        isA<ApiException>()
            .having((e) => e.status, 'status', 403)
            .having((e) => e.code, 'code', 'PASSWORD_CHANGE_REQUIRED'),
      ),
    );

    expect(await tokenStorage.readToken(), 'jwt-token');
    expect((await repository.getCachedProfile())?.mustChangePassword, isTrue);
  });

  test('HTTP 401 and logoutLocal clear auth data while preserving SQLite and sync_queue', () async {
    final appDatabase = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    final db = await appDatabase.database;
    addTearDown(appDatabase.close);

    final syncQueueDao = SyncQueueDao(db);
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

    final loginAdapter = _FakeHttpClientAdapter(
      (_) => _jsonResponse(200, {
        'accessToken': 'valid-jwt',
        'tokenType': 'Bearer',
        'expiresIn': 43200,
        'user': _profileJson(mustChangePassword: false),
      }),
    );
    await buildRepository(loginAdapter).login(
      identification: '0100000017',
      password: 'Password1',
    );

    // Trigger 401 on /auth/me -> clears JWT & cached profile, preserves sync_queue
    final unauthorizedAdapter = _FakeHttpClientAdapter(
      (_) => _jsonResponse(401, {
        'status': 401,
        'code': 'UNAUTHORIZED',
        'message': 'Sesión no válida o expirada.',
      }),
    );
    final repository = buildRepository(unauthorizedAdapter);

    await expectLater(
      repository.getCurrentProfile(),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
    );

    expect(await repository.hasStoredToken(), isFalse);
    expect(await repository.getCachedProfile(), isNull);
    expect(await syncQueueDao.findByStatus(SyncStatus.pending), hasLength(1));

    // Re-login and test explicit logoutLocal -> clears auth data, preserves SQLite & sync_queue
    await buildRepository(loginAdapter).login(
      identification: '0100000017',
      password: 'Password1',
    );
    expect(await repository.hasStoredToken(), isTrue);

    await repository.logoutLocal();

    expect(await repository.hasStoredToken(), isFalse);
    expect(await repository.getCachedProfile(), isNull);
    expect(await syncQueueDao.findByStatus(SyncStatus.pending), hasLength(1));
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = '${DbTables.syncQueue}'",
    );
    expect(tables, hasLength(1));
  });

  test('returns null and cleans up when cached profile JSON is corrupted', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      AuthLocalDataSourceImpl.cachedProfileKey: '{corrupted-json',
    });

    final cached = await localDataSource.readCachedProfile();

    expect(cached, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(AuthLocalDataSourceImpl.cachedProfileKey), isFalse);
  });
}
