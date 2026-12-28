import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';
import '../../../core/network/api_exception.dart';
import '../../models/login_response_model.dart';
import '../../models/user_profile_model.dart';

/// Contract for remote authentication requests against the Spring Boot API.
abstract interface class AuthRemoteDataSource {
  Future<LoginResponseModel> login({
    required String identification,
    required String password,
  });

  Future<UserProfileModel> getCurrentProfile();

  Future<UserProfileModel> updateProfile({
    required String email,
    String? phone,
  });

  Future<LoginResponseModel> changePassword({
    required String currentPassword,
    required String newPassword,
  });
}

/// Consumes `/auth/login`, `/auth/me`, and `/auth/change-password` via [ApiClient].
class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  const AuthRemoteDataSourceImpl({required ApiClient apiClient})
      : _apiClient = apiClient;

  static const String loginPath = '/auth/login';
  static const String mePath = '/auth/me';
  static const String changePasswordPath = '/auth/change-password';

  final ApiClient _apiClient;

  @override
  Future<LoginResponseModel> login({
    required String identification,
    required String password,
  }) async {
    try {
      final response = await _apiClient.dio.post<dynamic>(
        loginPath,
        data: <String, dynamic>{
          'identification': identification,
          'password': password,
        },
      );
      return LoginResponseModel.fromJson(_requireJsonMap(response.data));
    } on DioException catch (e) {
      throw ApiClient.mapDioException(e);
    } on FormatException {
      throw _invalidResponseException();
    }
  }

  @override
  Future<UserProfileModel> getCurrentProfile() async {
    try {
      final response = await _apiClient.dio.get<dynamic>(mePath);
      return UserProfileModel.fromJson(_requireJsonMap(response.data));
    } on DioException catch (e) {
      throw ApiClient.mapDioException(e);
    } on FormatException {
      throw _invalidResponseException();
    }
  }

  @override
  Future<UserProfileModel> updateProfile({
    required String email,
    String? phone,
  }) async {
    try {
      final response = await _apiClient.dio.patch<dynamic>(
        mePath,
        data: <String, dynamic>{
          'email': email,
          'phone': phone,
        },
      );
      return UserProfileModel.fromJson(_requireJsonMap(response.data));
    } on DioException catch (e) {
      throw ApiClient.mapDioException(e);
    } on FormatException {
      throw _invalidResponseException();
    }
  }

  @override
  Future<LoginResponseModel> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final response = await _apiClient.dio.post<dynamic>(
        changePasswordPath,
        data: <String, dynamic>{
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        },
      );
      return LoginResponseModel.fromJson(_requireJsonMap(response.data));
    } on DioException catch (e) {
      throw ApiClient.mapDioException(e);
    } on FormatException {
      throw _invalidResponseException();
    }
  }

  Map<String, dynamic> _requireJsonMap(dynamic data) {
    if (data is Map<String, dynamic>) {
      return data;
    }
    throw const FormatException('Expected JSON object response.');
  }

  ApiException _invalidResponseException() {
    return const ApiException(
      error: ApiError(
        status: 0,
        code: 'INVALID_RESPONSE',
        message: 'La respuesta del servidor no tiene el formato esperado.',
      ),
    );
  }
}
