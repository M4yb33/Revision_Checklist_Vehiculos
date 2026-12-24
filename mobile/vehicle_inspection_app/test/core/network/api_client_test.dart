import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vehicle_inspection_app/core/constants/api_constants.dart';
import 'package:vehicle_inspection_app/core/network/api_client.dart';

void main() {
  test('uses default baseUrl and configured timeouts', () {
    final client = ApiClient();

    expect(client.dio.options.baseUrl, 'http://10.0.2.2:8080/api/v1');
    expect(client.dio.options.connectTimeout, ApiConstants.connectTimeout);
    expect(client.dio.options.receiveTimeout, ApiConstants.receiveTimeout);
    expect(client.dio.options.sendTimeout, ApiConstants.sendTimeout);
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
            {'field': 'weekStartDate', 'message': 'Debe corresponder al lunes de la semana'},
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
}
