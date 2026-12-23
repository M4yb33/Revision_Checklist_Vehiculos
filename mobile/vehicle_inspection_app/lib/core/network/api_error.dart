class ApiFieldError {
  const ApiFieldError({
    required this.field,
    required this.message,
  });

  final String field;
  final String message;

  factory ApiFieldError.fromJson(Map<String, dynamic> json) {
    return ApiFieldError(
      field: json['field']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
    );
  }
}

class ApiError {
  const ApiError({
    required this.status,
    required this.code,
    required this.message,
    this.timestamp,
    this.path,
    this.fieldErrors = const [],
  });

  final DateTime? timestamp;
  final int status;
  final String code;
  final String message;
  final String? path;
  final List<ApiFieldError> fieldErrors;

  factory ApiError.fromJson(Map<String, dynamic> json) {
    final rawFieldErrors = json['fieldErrors'];
    final parsedFieldErrors = rawFieldErrors is List
        ? rawFieldErrors
            .whereType<Map<String, dynamic>>()
            .map(ApiFieldError.fromJson)
            .toList(growable: false)
        : const <ApiFieldError>[];

    final rawTimestamp = json['timestamp']?.toString();

    return ApiError(
      timestamp: rawTimestamp != null ? DateTime.tryParse(rawTimestamp) : null,
      status: (json['status'] as num?)?.toInt() ?? 0,
      code: json['code']?.toString() ?? 'UNKNOWN_ERROR',
      message: json['message']?.toString() ?? 'Error inesperado en la solicitud.',
      path: json['path']?.toString(),
      fieldErrors: parsedFieldErrors,
    );
  }
}
