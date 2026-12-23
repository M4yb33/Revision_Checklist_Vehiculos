import 'package:dio/dio.dart';

import '../constants/api_constants.dart';
import 'api_error.dart';
import 'api_exception.dart';

class ApiClient {
  ApiClient({
    String? baseUrl,
    Duration? connectTimeout,
    Duration? receiveTimeout,
    Duration? sendTimeout,
    Dio? dio,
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
            );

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
            message: 'Tiempo de espera agotado al conectar con el servidor.',
          ),
        ),
      DioExceptionType.connectionError => const ApiException(
          isNetworkError: true,
          error: ApiError(
            status: 0,
            code: 'NETWORK_ERROR',
            message: 'No se pudo establecer conexión con el servidor.',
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
