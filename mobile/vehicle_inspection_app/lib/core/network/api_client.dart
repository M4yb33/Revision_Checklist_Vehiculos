import 'dart:async';

import 'package:dio/dio.dart';

import '../constants/api_constants.dart';
import '../storage/secure_token_storage.dart';
import 'api_error.dart';
import 'api_exception.dart';

/// HTTP client wrapper around [Dio] configured for the Spring Boot API.
///
/// When [tokenStorage] is provided, attaches `Authorization: Bearer <token>` to authenticated
/// requests and notifies auth-level callbacks on `401` or `403 PASSWORD_CHANGE_REQUIRED` without
/// performing navigation or recursive retries.
class ApiClient {
  ApiClient({
    String? baseUrl,
    Duration? connectTimeout,
    Duration? receiveTimeout,
    Duration? sendTimeout,
    Dio? dio,
    TokenStorage? tokenStorage,
    FutureOr<void> Function()? onUnauthorized,
    FutureOr<void> Function()? onPasswordChangeRequired,
  }) : dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl ?? ApiConstants.baseUrl,
                connectTimeout: connectTimeout ?? ApiConstants.connectTimeout,
                receiveTimeout: receiveTimeout ?? ApiConstants.receiveTimeout,
                sendTimeout: sendTimeout ?? ApiConstants.sendTimeout,
                headers: const {
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                },
              ),
            ) {
    if (tokenStorage != null ||
        onUnauthorized != null ||
        onPasswordChangeRequired != null) {
      this.dio.interceptors.add(
            _AuthInterceptor(
              tokenStorage: tokenStorage,
              onUnauthorized: onUnauthorized,
              onPasswordChangeRequired: onPasswordChangeRequired,
            ),
          );
    }
  }

  static const String passwordChangeRequiredCode = 'PASSWORD_CHANGE_REQUIRED';

  final Dio dio;

  static ApiException mapDioException(DioException exception) {
    final responseData = exception.response?.data;
    if (responseData is Map<String, dynamic> &&
        responseData.containsKey('status') &&
        responseData.containsKey('code')) {
      return ApiException(error: ApiError.fromJson(responseData));
    }

    final statusCode = exception.response?.statusCode ?? 0;
    return switch (exception.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        const ApiException(
          isNetworkError: true,
          error: ApiError(
            status: 0,
            code: 'TIMEOUT',
            message:
                'Tiempo de espera agotado al conectar con el servidor. Verifica que el servicio esté disponible.',
          ),
        ),
      DioExceptionType.connectionError => const ApiException(
          isNetworkError: true,
          error: ApiError(
            status: 0,
            code: 'NETWORK_ERROR',
            message:
                'No se pudo establecer conexión con el servidor. Verifica tu red o la dirección del servidor.',
          ),
        ),
      _ => ApiException(
          error: ApiError(
            status: statusCode,
            code: 'HTTP_ERROR',
            message: 'Error de comunicación con el servidor.',
          ),
        ),
    };
  }
}

class _AuthInterceptor extends Interceptor {
  _AuthInterceptor({
    required this.tokenStorage,
    required this.onUnauthorized,
    required this.onPasswordChangeRequired,
  });

  static const String _authHandledKey = '_auth_error_handled';
  static const String _loginPath = '/auth/login';

  final TokenStorage? tokenStorage;
  final FutureOr<void> Function()? onUnauthorized;
  final FutureOr<void> Function()? onPasswordChangeRequired;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final hasExplicitAuthHeader = options.headers.keys.any(
      (key) => key.toLowerCase() == 'authorization',
    );

    if (tokenStorage != null &&
        !hasExplicitAuthHeader &&
        !_isPublicLoginRequest(options)) {
      final token = await tokenStorage!.readToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }

    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    // Guard against duplicate handling or recursive callbacks on the same request.
    if (err.requestOptions.extra[_authHandledKey] == true) {
      handler.next(err);
      return;
    }

    final mapped = ApiClient.mapDioException(err);
    final status = mapped.status;

    if (status == 401 && !_isPublicLoginRequest(err.requestOptions)) {
      err.requestOptions.extra[_authHandledKey] = true;
      await _safeInvoke(onUnauthorized);
    } else if (status == 403 &&
        mapped.code == ApiClient.passwordChangeRequiredCode) {
      err.requestOptions.extra[_authHandledKey] = true;
      await _safeInvoke(onPasswordChangeRequired);
    }
    // HTTP 400 (including INVALID_CURRENT_PASSWORD and VALIDATION_ERROR) and generic 403
    // must never trigger session logout or retries.

    handler.next(err);
  }

  bool _isPublicLoginRequest(RequestOptions options) {
    final normalizedPath = options.path.toLowerCase();
    return normalizedPath == _loginPath ||
        normalizedPath.endsWith('/auth/login');
  }

  Future<void> _safeInvoke(FutureOr<void> Function()? callback) async {
    if (callback == null) {
      return;
    }
    try {
      await callback();
    } catch (_) {
      // Never swallow the original Dio error if a listener fails.
    }
  }
}
