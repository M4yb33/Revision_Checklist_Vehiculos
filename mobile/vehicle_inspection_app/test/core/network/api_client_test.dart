import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vehicle_inspection_app/core/constants/api_constants.dart';
import 'package:vehicle_inspection_app/core/network/api_client.dart';
import 'package:vehicle_inspection_app/core/storage/secure_token_storage.dart';

class _InMemoryTokenStorage implements TokenStorage {
  _InMemoryTokenStorage([this._token]);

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
  _FakeHttpClientAdapter(this._onFetch);

  final ResponseBody Function(RequestOptions options) _onFetch;
  final List<RequestOptions> recordedRequests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    recordedRequests.add(options);
    return _onFetch(options);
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

void main() {
  test('uses platform-resolved baseUrl and configured timeouts', () {
    final client = ApiClient();

    expect(client.dio.options.baseUrl, ApiConstants.baseUrl);
    expect(client.dio.options.connectTimeout, ApiConstants.connectTimeout);
    expect(client.dio.options.receiveTimeout, ApiConstants.receiveTimeout);
    expect(client.dio.options.sendTimeout, ApiConstants.sendTimeout);

    expect(
      ApiConstants.resolveBaseUrl(
        configuredOverride: '',
        isWebOverride: false,
        platformOverride: TargetPlatform.android,
      ),
      'http://10.0.2.2:8080/api/v1',
    );
    expect(
      ApiConstants.resolveBaseUrl(
        configuredOverride: '',
        isWebOverride: false,
        platformOverride: TargetPlatform.iOS,
      ),
      'http://localhost:8080/api/v1',
    );
    expect(
      ApiConstants.resolveBaseUrl(
        configuredOverride: '',
        isWebOverride: true,
        platformOverride: TargetPlatform.android,
      ),
      'http://localhost:8080/api/v1',
    );
    expect(
      ApiConstants.resolveBaseUrl(
        configuredOverride: 'http://192.168.1.50:8080/api/v1',
        isWebOverride: false,
        platformOverride: TargetPlatform.android,
      ),
      'http://192.168.1.50:8080/api/v1',
    );
  });

  test('parses backend unified error format', () {
    final requestOptions = RequestOptions(path: '/inspections');
    final dioError = DioException(
      requestOptions: requestOptions,
      type: DioExceptionType.badResponse,
      response: Response<Map<String, dynamic>>(
        requestOptions: requestOptions,
        statusCode: 400,
        data: {
          'timestamp': '2026-12-24T14:30:00Z',
          'status': 400,
          'code': 'VALIDATION_ERROR',
          'message': 'Los datos enviados contienen errores de validacion.',
          'path': '/api/v1/inspections',
          'fieldErrors': [
            {
              'field': 'weekStartDate',
              'message': 'Debe corresponder al lunes de la semana',
            },
          ],
        },
      ),
    );

    final mapped = ApiClient.mapDioException(dioError);

    expect(mapped.status, 400);
    expect(mapped.code, 'VALIDATION_ERROR');
    expect(mapped.error.path, '/api/v1/inspections');
    expect(mapped.error.fieldErrors, hasLength(1));
    expect(mapped.error.fieldErrors.first.field, 'weekStartDate');
  });

  test('maps timeout errors as network errors', () {
    final dioError = DioException(
      requestOptions: RequestOptions(path: '/inspections'),
      type: DioExceptionType.connectionTimeout,
    );

    final mapped = ApiClient.mapDioException(dioError);

    expect(mapped.isNetworkError, isTrue);
    expect(mapped.code, 'TIMEOUT');
  });

  group('Auth interceptor', () {
    test('attaches Bearer token when stored and skips when absent or on login', () async {
      final tokenStorage = _InMemoryTokenStorage('test-jwt-token');
      final adapter = _FakeHttpClientAdapter(
        (_) => _jsonResponse(200, {'ok': true}),
      );
      final client = ApiClient(tokenStorage: tokenStorage);
      client.dio.httpClientAdapter = adapter;

      await client.dio.get<Map<String, dynamic>>('/auth/me');
      expect(
        adapter.recordedRequests.last.headers['Authorization'],
        'Bearer test-jwt-token',
      );

      await client.dio.post<Map<String, dynamic>>('/auth/login', data: {});
      expect(
        adapter.recordedRequests.last.headers.containsKey('Authorization'),
        isFalse,
      );

      await tokenStorage.deleteToken();
      await client.dio.get<Map<String, dynamic>>('/auth/me');
      expect(
        adapter.recordedRequests.last.headers.containsKey('Authorization'),
        isFalse,
      );
    });

    test('triggers onUnauthorized once on HTTP 401 for protected routes without retry', () async {
      var unauthorizedCalls = 0;
      var passwordChangeCalls = 0;
      final adapter = _FakeHttpClientAdapter(
        (_) => _jsonResponse(401, {
          'status': 401,
          'code': 'UNAUTHORIZED',
          'message': 'Sesión no válida o expirada.',
        }),
      );
      final client = ApiClient(
        tokenStorage: _InMemoryTokenStorage('expired-jwt'),
        onUnauthorized: () => unauthorizedCalls++,
        onPasswordChangeRequired: () => passwordChangeCalls++,
      );
      client.dio.httpClientAdapter = adapter;

      await expectLater(
        client.dio.get<Map<String, dynamic>>('/auth/me'),
        throwsA(isA<DioException>()),
      );

      expect(adapter.recordedRequests, hasLength(1));
      expect(unauthorizedCalls, 1);
      expect(passwordChangeCalls, 0);
    });

    test('does not trigger onUnauthorized on HTTP 401 from /auth/login', () async {
      var unauthorizedCalls = 0;
      final adapter = _FakeHttpClientAdapter(
        (_) => _jsonResponse(401, {
          'status': 401,
          'code': 'UNAUTHORIZED',
          'message': 'Credenciales inválidas.',
        }),
      );
      final client = ApiClient(
        tokenStorage: _InMemoryTokenStorage(),
        onUnauthorized: () => unauthorizedCalls++,
      );
      client.dio.httpClientAdapter = adapter;

      await expectLater(
        client.dio.post<Map<String, dynamic>>('/auth/login', data: {}),
        throwsA(isA<DioException>()),
      );

      expect(unauthorizedCalls, 0);
    });

    test('triggers onPasswordChangeRequired on HTTP 403 PASSWORD_CHANGE_REQUIRED only', () async {
      var unauthorizedCalls = 0;
      var passwordChangeCalls = 0;
      final adapter = _FakeHttpClientAdapter(
        (options) => options.path == '/inspections'
            ? _jsonResponse(403, {
                'status': 403,
                'code': 'PASSWORD_CHANGE_REQUIRED',
                'message': 'Debes cambiar tu contraseña temporal antes de continuar.',
              })
            : _jsonResponse(403, {
                'status': 403,
                'code': 'FORBIDDEN',
                'message': 'No se puede acceder con estas credenciales.',
              }),
      );
      final client = ApiClient(
        tokenStorage: _InMemoryTokenStorage('temp-jwt'),
        onUnauthorized: () => unauthorizedCalls++,
        onPasswordChangeRequired: () => passwordChangeCalls++,
      );
      client.dio.httpClientAdapter = adapter;

      await expectLater(
        client.dio.get<Map<String, dynamic>>('/inspections'),
        throwsA(isA<DioException>()),
      );
      expect(passwordChangeCalls, 1);
      expect(unauthorizedCalls, 0);

      await expectLater(
        client.dio.get<Map<String, dynamic>>('/other'),
        throwsA(isA<DioException>()),
      );
      expect(passwordChangeCalls, 1);
      expect(unauthorizedCalls, 0);
    });

    test('does not trigger logout on HTTP 400 INVALID_CURRENT_PASSWORD or VALIDATION_ERROR', () async {
      var unauthorizedCalls = 0;
      var passwordChangeCalls = 0;
      final adapter = _FakeHttpClientAdapter(
        (options) => options.path == '/auth/change-password'
            ? _jsonResponse(400, {
                'status': 400,
                'code': 'INVALID_CURRENT_PASSWORD',
                'message': 'La contraseña actual es incorrecta.',
              })
            : _jsonResponse(400, {
                'status': 400,
                'code': 'VALIDATION_ERROR',
                'message': 'Revisa los datos ingresados.',
              }),
      );
      final client = ApiClient(
        tokenStorage: _InMemoryTokenStorage('valid-jwt'),
        onUnauthorized: () => unauthorizedCalls++,
        onPasswordChangeRequired: () => passwordChangeCalls++,
      );
      client.dio.httpClientAdapter = adapter;

      await expectLater(
        client.dio.post<Map<String, dynamic>>('/auth/change-password', data: {}),
        throwsA(isA<DioException>()),
      );
      await expectLater(
        client.dio.post<Map<String, dynamic>>('/inspections', data: {}),
        throwsA(isA<DioException>()),
      );

      expect(unauthorizedCalls, 0);
      expect(passwordChangeCalls, 0);
    });
  });
}
