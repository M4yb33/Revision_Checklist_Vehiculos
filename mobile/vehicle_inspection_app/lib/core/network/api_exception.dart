import 'api_error.dart';

class ApiException implements Exception {
  const ApiException({
    required this.error,
    this.isNetworkError = false,
  });

  final ApiError error;
  final bool isNetworkError;

  int get status => error.status;
  String get code => error.code;
  String get message => error.message;

  @override
  String toString() => 'ApiException(${error.status} ${error.code}: ${error.message})';
}
