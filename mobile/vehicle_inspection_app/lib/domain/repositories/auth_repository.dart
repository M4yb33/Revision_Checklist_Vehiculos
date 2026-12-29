import '../entities/auth_session.dart';
import '../entities/inspector_profile.dart';

/// Domain contract for inspector authentication, profile retrieval, and local session storage.
abstract interface class AuthRepository {
  /// Authenticates with an Ecuadorian ID and password, persisting the JWT and profile locally.
  Future<AuthSession> login({
    required String identification,
    required String password,
  });

  /// Fetches the live inspector profile from the backend and refreshes the local cache.
  Future<InspectorProfile> getCurrentProfile();

  /// Updates only the authenticated inspector's email and optional phone number.
  Future<InspectorProfile> updateProfile({
    required String email,
    String? phone,
  });

  /// Changes the authenticated inspector's password, replaces the stored JWT, and updates cache.
  Future<AuthSession> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  /// Clears only local authentication data (JWT and cached profile), keeping SQLite data intact.
  Future<void> logoutLocal();

  /// Returns the cached non-sensitive inspector profile for potential offline session restoration.
  Future<InspectorProfile?> getCachedProfile();

  /// Reports whether a JWT access token is currently stored on the device.
  Future<bool> hasStoredToken();

  /// Returns the stored JWT access token, or `null` if none is saved.
  Future<String?> getStoredToken();
}
