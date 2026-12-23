import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vehicle_inspection_app/core/constants/api_constants.dart';
import 'package:vehicle_inspection_app/core/network/api_client.dart';

void main() {
  test('usa URL por defecto y tiempos de espera configurados', () {
    final client = ApiClient();

    expect(client.dio.options.baseUrl, 'http://10.0.2.2:8080/api/v1');
    expect(client.dio.options.connectTimeout, ApiConstants.connectTimeout);
    expect(client.dio.options.receiveTimeout, ApiConstants.receiveTimeout);
    expect(client.dio.options.sendTimeout, ApiConstants.sendTimeout);
  });

  test('interpreta el formato unico de error del backend', () {
    final requestOptions = RequestOptions(path: '/revisiones');
    final dioError = DioException(
      requestOptions: requestOptions,
      type: DioExceptionType.badResponse,
      response: Response<Map<String, dynamic>>(
        requestOptions: requestOptions,
        statusCode: 400,
        data: {
          'timestamp': '2026-12-23T17:30:00Z',
          'status': 400,
          'code': 'VALIDATION_ERROR',
          'message': 'Los datos enviados contienen errores de validacion.',
          'path': '/api/v1/revisiones',
          'fieldErrors': [
            {'field': 'fecIniRev', 'message': 'Debe corresponder al lunes de la semana'},
          ],
        },
      ),
    );

    final mapped = ApiClient.mapDioException(dioError);

    expect(mapped.status, 400);
    expect(mapped.code, 'VALIDATION_ERROR');
    expect(mapped.error.path, '/api/v1/revisiones');
    expect(mapped.error.fieldErrors, hasLength(1));
    expect(mapped.error.fieldErrors.first.field, 'fecIniRev');
  });

  test('mapea errores de timeout como error de red', () {
    final dioError = DioException(
      requestOptions: RequestOptions(path: '/revisiones'),
      type: DioExceptionType.connectionTimeout,
    );

    final mapped = ApiClient.mapDioException(dioError);

    expect(mapped.isNetworkError, isTrue);
    expect(mapped.code, 'TIMEOUT');
  });
}
