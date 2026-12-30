import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/entities/inspector_profile.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/local/auth_local_datasource.dart';
import '../datasources/remote/auth_remote_datasource.dart';

/// Coordinates remote authentication endpoints with local JWT and profile cache.
///
/// Keeps local state consistent with backend rules:
/// - Persists the JWT in secure storage and the non-sensitive profile in cache.
/// - Clears auth state on HTTP 401 while keeping SQLite and `sync_queue` intact.
/// - Preserves the token on HTTP 403 `PASSWORD_CHANGE_REQUIRED` so the inspector
///   can complete the mandatory password change flow.
/// - Does not clear local auth state on temporary network errors.
class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({
    required AuthRemoteDataSource remoteDataSource,
    required AuthLocalDataSource localDataSource,
    DateTime Function()? clock,
  })  : _remoteDataSource = remoteDataSource,
        _localDataSource = localDataSource,
        _clock = clock ?? DateTime.now;

  final AuthRemoteDataSource _remoteDataSource;
  final AuthLocalDataSource _localDataSource;
  final DateTime Function() _clock;

  @override
  Future<AuthSession> login({
    required String identification,
    required String password,
  }) async {
    final response = await _remoteDataSource.login(
      identification: identification,
      password: password,
    );

    await _localDataSource.saveToken(response.accessToken);
    await _localDataSource.saveCachedProfile(response.user);

    return response.toAuthSession(now: _clock());
  }

  @override
  Future<InspectorProfile> getCurrentProfile() async {
    try {
      final profileModel = await _remoteDataSource.getCurrentProfile();
      await _localDataSource.saveCachedProfile(profileModel);
      return profileModel.toEntity();
    } on ApiException catch (e) {
      await _handleAuthError(e);
      rethrow;
    }
  }

  @override
  Future<InspectorProfile> updateProfile({
    required String email,
    String? phone,
  }) async {
    try {
      final updatedModel = await _remoteDataSource.updateProfile(
        email: email,
        phone: phone,
      );
      await _localDataSource.saveCachedProfile(updatedModel);
      return updatedModel.toEntity();
    } on ApiException catch (e) {
      await _handleAuthError(e);
      rethrow;
    }
  }

  @override
  Future<AuthSession> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      final response = await _remoteDataSource.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );

      // Replace the previous JWT and persist the updated profile (mustChangePassword: false).
      await _localDataSource.saveToken(response.accessToken);
      await _localDataSource.saveCachedProfile(response.user);

      return response.toAuthSession(now: _clock());
    } on ApiException catch (e) {
      await _handleAuthError(e);
      rethrow;
    }
  }

  @override
  Future<void> logoutLocal() {
    return _localDataSource.clearAuthData();
  }

  @override
  Future<InspectorProfile?> getCachedProfile() async {
    final cached = await _localDataSource.readCachedProfile();
    return cached?.toEntity();
  }

  @override
  Future<bool> hasStoredToken() {
    return _localDataSource.hasToken();
  }

  @override
  Future<String?> getStoredToken() {
    return _localDataSource.readToken();
  }

  /// Handles backend auth error side effects without touching SQLite.
  ///
  /// - HTTP 401: token is invalid or expired -> clear local JWT and profile.
  /// - HTTP 403 `PASSWORD_CHANGE_REQUIRED`: keep token so the user can call
  ///   `/auth/change-password`, and flag the cached profile so Home stays blocked.
  /// - Network errors: leave local state untouched to allow offline continuity.
  Future<void> _handleAuthError(ApiException exception) async {
    if (exception.status == 401) {
      await _localDataSource.clearAuthData();
      return;
    }

    if (exception.status == 403 &&
        exception.code == ApiClient.passwordChangeRequiredCode) {
      await _localDataSource.markPasswordChangeRequired();
    }
  }
}
