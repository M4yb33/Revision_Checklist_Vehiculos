import 'package:flutter/foundation.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/utils/jwt_expiration_decoder.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/entities/inspector_profile.dart';
import '../../domain/repositories/auth_repository.dart';

/// Top-level authentication states exposed to the UI.
enum AuthStatus {
  initial,
  loading,
  unauthenticated,
  authenticated,
  offlineLimited,
  passwordChangeRequired,
}

/// Centralized authentication state manager backed by [AuthRepository].
///
/// Key design rules:
/// - Restores valid sessions on startup from secure storage and validates them
///   against `GET /api/v1/auth/me` when online.
/// - Differentiates an expired JWT (always logs out, even offline) from a
///   temporary network loss (keeps active session or enters `offlineLimited`).
/// - Blocks Home when `mustChangePassword == true` (online and offline) until
///   the backend confirms the password change and issues a fresh JWT.
/// - Preserves SQLite inspections and `sync_queue` across logout and 401s.
class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required AuthRepository repository,
    bool strictSession = false,
    DateTime Function()? clock,
  })  : _repository = repository,
        _strictSession = strictSession,
        _clock = clock ?? DateTime.now,
        _status =
            strictSession ? AuthStatus.unauthenticated : AuthStatus.initial;

  static const String _sessionExpiredMessage = 'Sesión no válida o expirada.';
  static const String _passwordChangeRequiredMessage =
      'Debes cambiar tu contraseña temporal antes de continuar.';
  static const String _offlinePasswordChangeMessage =
      'Conéctate a internet para cambiar tu contraseña temporal.';
  static const String _unexpectedErrorMessage =
      'Ocurrió un error inesperado. Intenta nuevamente.';

  final AuthRepository _repository;
  final bool _strictSession;
  final DateTime Function() _clock;

  AuthStatus _status;
  InspectorProfile? _profile;
  AuthSession? _session;
  DateTime? _tokenExpiresAtUtc;
  String? _errorMessage;
  bool _isBusy = false;
  Future<void>? _logoutFuture;

  AuthStatus get status => _status;
  InspectorProfile? get profile => _profile;
  AuthSession? get session => _session;
  DateTime? get tokenExpiresAtUtc => _tokenExpiresAtUtc;
  String? get errorMessage => _errorMessage;
  bool get isBusy => _isBusy;

  bool get isAuthenticated =>
      (_status == AuthStatus.authenticated ||
          _status == AuthStatus.offlineLimited) &&
      _profile != null;
  bool get isOffline => _status == AuthStatus.offlineLimited;
  bool get requiresPasswordChange =>
      _status == AuthStatus.passwordChangeRequired;

  /// Initializes session state on app startup.
  ///
  /// 1. Reads the securely stored JWT.
  /// 2. Checks local `exp` validity in UTC (rejecting & deleting expired tokens
  ///    even when offline).
  /// 3. Validates against `GET /api/v1/auth/me` when online.
  /// 4. Restores `offlineLimited` only on genuine network errors when a valid
  ///    non-expired JWT and cached profile (with `mustChangePassword == false`) exist.
  Future<void> initialize() async {
    _status = AuthStatus.loading;
    _errorMessage = null;
    notifyListeners();

    if (_strictSession) {
      await _repository.logoutLocal();
      _setUnauthenticated();
      return;
    }

    final token = await _readStoredTokenSafely();
    if (token == null || token.isEmpty) {
      final hasToken = await _repository.hasStoredToken();
      if (!hasToken) {
        _setUnauthenticated();
        return;
      }
      // Fallback for test stubs that override only hasStoredToken() without returning a JWT string.
      _tokenExpiresAtUtc = null;
    } else {
      final expiresAtUtc = JwtExpirationDecoder.extractExpirationUtc(token);
      if (expiresAtUtc == null ||
          JwtExpirationDecoder.isExpired(token, now: _clock())) {
        await _repository.logoutLocal();
        _setUnauthenticated(message: _sessionExpiredMessage);
        return;
      }
      _tokenExpiresAtUtc = expiresAtUtc;
    }

    try {
      final liveProfile = await _repository.getCurrentProfile();
      _applyOnlineProfile(liveProfile);
    } on ApiException catch (e) {
      await _handleRestoreApiException(e, storedToken: token);
    } catch (_) {
      // Never interpret unexpected/configuration errors as offline connectivity.
      _setUnauthenticated(message: _unexpectedErrorMessage);
    }
  }

  /// Signs in an inspector with Ecuadorian ID and password.
  Future<bool> login({
    required String identification,
    required String password,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final session = await _repository.login(
        identification: identification,
        password: password,
      );
      await _syncTokenExpirationFromStorage(fallback: session.expiresAt);
      _applySession(session);
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _status = AuthStatus.unauthenticated;
      _profile = null;
      _session = null;
      _tokenExpiresAtUtc = null;
      return false;
    } catch (_) {
      _errorMessage = _unexpectedErrorMessage;
      _status = AuthStatus.unauthenticated;
      _profile = null;
      _session = null;
      _tokenExpiresAtUtc = null;
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Refreshes the authenticated inspector profile from PostgreSQL.
  Future<bool> refreshProfile() async {
    if (await checkSessionExpiration()) {
      return false;
    }

    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final liveProfile = await _repository.getCurrentProfile();
      _applyOnlineProfile(liveProfile, notify: false);
      return true;
    } on ApiException catch (e) {
      if (e.status == 401) {
        await handleUnauthorized(message: e.message);
      } else if (e.status == 403 &&
          e.code == ApiClient.passwordChangeRequiredCode) {
        await handlePasswordChangeRequired(message: e.message);
      } else {
        _errorMessage = e.message;
      }
      return false;
    } catch (_) {
      _errorMessage = _unexpectedErrorMessage;
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Changes the inspector's password and transitions to [AuthStatus.authenticated]
  /// only after the backend confirms `mustChangePassword == false`.
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updatedSession = await _repository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      await _syncTokenExpirationFromStorage(fallback: updatedSession.expiresAt);
      _applySession(updatedSession, notify: false);
      return !updatedSession.requiresPasswordChange;
    } on ApiException catch (e) {
      if (e.status == 401) {
        await handleUnauthorized(message: e.message);
      } else {
        _errorMessage = e.message;
      }
      return false;
    } catch (_) {
      _errorMessage = _unexpectedErrorMessage;
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Updates only the authenticated inspector's email and optional phone number.
  Future<bool> updateProfile({
    required String email,
    String? phone,
  }) async {
    if (await checkSessionExpiration()) {
      return false;
    }

    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updatedProfile = await _repository.updateProfile(
        email: email,
        phone: phone,
      );
      _applyOnlineProfile(updatedProfile, notify: false);
      return true;
    } on ApiException catch (e) {
      if (e.status == 401) {
        await handleUnauthorized(message: e.message);
      } else if (e.status == 403 &&
          e.code == ApiClient.passwordChangeRequiredCode) {
        await handlePasswordChangeRequired(message: e.message);
      } else {
        _errorMessage = e.message;
      }
      return false;
    } catch (_) {
      _errorMessage = _unexpectedErrorMessage;
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Checks whether the active session's JWT has expired locally (UTC comparison),
  /// including during offline usage or upon returning from background.
  ///
  /// When expired, removes the token from secure storage, clears auth state,
  /// preserves SQLite operational data, and returns `true`.
  Future<bool> checkSessionExpiration() async {
    if (!isAuthenticated && !requiresPasswordChange) {
      return false;
    }

    final nowUtc = _clock().toUtc();
    DateTime? expiresAtUtc = _tokenExpiresAtUtc ?? _session?.expiresAt?.toUtc();

    if (expiresAtUtc == null) {
      final token = await _readStoredTokenSafely();
      if (token != null && token.isNotEmpty) {
        expiresAtUtc = JwtExpirationDecoder.extractExpirationUtc(token);
        _tokenExpiresAtUtc = expiresAtUtc;
        if (expiresAtUtc == null) {
          await logout(message: _sessionExpiredMessage);
          return true;
        }
      }
    }

    if (expiresAtUtc != null && !nowUtc.isBefore(expiresAtUtc)) {
      await logout(message: _sessionExpiredMessage);
      return true;
    }

    return false;
  }

  /// Synchronously invalidates the active session while preserving SQLite.
  Future<void> invalidateOnBackground() {
    _profile = null;
    _session = null;
    _tokenExpiresAtUtc = null;
    _status = AuthStatus.unauthenticated;
    _errorMessage = null;
    notifyListeners();
    return logout();
  }

  /// Clears local authentication data (JWT in secure storage and cached profile)
  /// while preserving SQLite tables and `sync_queue`.
  ///
  /// Deduplicates concurrent calls (for example, parallel HTTP 401 responses)
  /// through `_logoutFuture` so teardown runs only once.
  Future<void> logout({String? message}) {
    final inFlight = _logoutFuture;
    if (inFlight != null) {
      return inFlight;
    }

    final future = _performLogout(message: message);
    _logoutFuture = future;
    return future.whenComplete(() {
      if (identical(_logoutFuture, future)) {
        _logoutFuture = null;
      }
    });
  }

  /// Callback wired to `ApiClient.onUnauthorized`.
  Future<void> handleUnauthorized({String? message}) {
    if (_status == AuthStatus.unauthenticated && _logoutFuture == null) {
      return Future<void>.value();
    }
    return logout(message: message ?? _sessionExpiredMessage);
  }

  /// Callback wired to `ApiClient.onPasswordChangeRequired`.
  Future<void> handlePasswordChangeRequired({String? message}) async {
    final cached = _profile ?? await _repository.getCachedProfile();
    final updatedProfile = cached?.copyWith(mustChangePassword: true);
    _profile = updatedProfile;
    _session = updatedProfile != null
        ? AuthSession(
            profile: updatedProfile,
            status: AuthSessionStatus.passwordChangeRequired,
            expiresAt: _tokenExpiresAtUtc,
          )
        : null;
    _status = AuthStatus.passwordChangeRequired;
    _errorMessage = message ?? _passwordChangeRequiredMessage;
    notifyListeners();
  }

  void clearError() {
    if (_errorMessage == null) {
      return;
    }
    _errorMessage = null;
    notifyListeners();
  }

  /// Lightweight connectivity and local expiration check while a session is active.
  ///
  /// - If the JWT expired locally (even offline), terminates the session and cleans storage.
  /// - If the backend responds `200`, refreshes/promotes `offlineLimited` -> `authenticated`.
  /// - If a real network error occurs while the JWT is still valid, preserves the session
  ///   and returns `false` so the UI reflects offline mode without logging out.
  Future<bool> checkBackendReachable() async {
    if (!isAuthenticated) {
      return true;
    }
    if (await checkSessionExpiration()) {
      return false;
    }
    try {
      final liveProfile = await _repository.getCurrentProfile();
      if (_status == AuthStatus.offlineLimited ||
          liveProfile.mustChangePassword) {
        _applyOnlineProfile(liveProfile);
      }
      return true;
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        return false;
      }
      if (e.status == 401) {
        await handleUnauthorized(message: e.message);
      } else if (e.status == 403 &&
          e.code == ApiClient.passwordChangeRequiredCode) {
        await handlePasswordChangeRequired(message: e.message);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> _readStoredTokenSafely() async {
    try {
      return await _repository.getStoredToken();
    } catch (_) {
      return null;
    }
  }

  Future<void> _syncTokenExpirationFromStorage({DateTime? fallback}) async {
    final token = await _readStoredTokenSafely();
    if (token != null && token.isNotEmpty) {
      final decoded = JwtExpirationDecoder.extractExpirationUtc(token);
      if (decoded != null) {
        _tokenExpiresAtUtc = decoded;
        return;
      }
    }
    _tokenExpiresAtUtc = fallback?.toUtc();
  }

  Future<void> _handleRestoreApiException(
    ApiException exception, {
    String? storedToken,
  }) async {
    if (exception.isNetworkError) {
      if (storedToken != null &&
          JwtExpirationDecoder.isExpired(storedToken, now: _clock())) {
        await _repository.logoutLocal();
        _setUnauthenticated(message: _sessionExpiredMessage);
        return;
      }

      final cached = await _repository.getCachedProfile();
      if (cached != null && !cached.mustChangePassword) {
        _profile = cached;
        _session = AuthSession(
          profile: cached,
          status: AuthSessionStatus.offlineLimited,
          expiresAt: _tokenExpiresAtUtc,
        );
        _status = AuthStatus.offlineLimited;
        _errorMessage = null;
        notifyListeners();
        return;
      }

      if (cached != null && cached.mustChangePassword) {
        _profile = cached;
        _session = AuthSession(
          profile: cached,
          status: AuthSessionStatus.passwordChangeRequired,
          expiresAt: _tokenExpiresAtUtc,
        );
        _status = AuthStatus.passwordChangeRequired;
        _errorMessage = _offlinePasswordChangeMessage;
        notifyListeners();
        return;
      }

      _setUnauthenticated(message: exception.message);
      return;
    }

    if (exception.status == 401) {
      await _repository.logoutLocal();
      _setUnauthenticated(message: exception.message);
      return;
    }

    if (exception.status == 403 &&
        exception.code == ApiClient.passwordChangeRequiredCode) {
      await handlePasswordChangeRequired(message: exception.message);
      return;
    }

    // HTTP 500 or any non-network API error must not activate offline mode.
    _setUnauthenticated(message: exception.message);
  }

  Future<void> _performLogout({String? message}) async {
    await _repository.logoutLocal();
    _setUnauthenticated(message: message);
  }

  void _applyOnlineProfile(InspectorProfile profile, {bool notify = true}) {
    final targetStatus = profile.mustChangePassword
        ? AuthSessionStatus.passwordChangeRequired
        : AuthSessionStatus.authenticated;
    _profile = profile;
    _session = AuthSession(
      profile: profile,
      status: targetStatus,
      expiresInSeconds: _session?.expiresInSeconds,
      expiresAt: _tokenExpiresAtUtc ?? _session?.expiresAt,
    );
    _status = profile.mustChangePassword
        ? AuthStatus.passwordChangeRequired
        : AuthStatus.authenticated;
    _errorMessage = null;
    if (notify) {
      notifyListeners();
    }
  }

  void _applySession(AuthSession session, {bool notify = true}) {
    final effectiveExpiresAt = _tokenExpiresAtUtc ?? session.expiresAt?.toUtc();
    _tokenExpiresAtUtc = effectiveExpiresAt;
    _session = AuthSession(
      profile: session.profile,
      status: session.status,
      expiresInSeconds: session.expiresInSeconds,
      expiresAt: effectiveExpiresAt,
    );
    _profile = session.profile;
    _status = session.requiresPasswordChange
        ? AuthStatus.passwordChangeRequired
        : AuthStatus.authenticated;
    _errorMessage = null;
    if (notify) {
      notifyListeners();
    }
  }

  void _setUnauthenticated({String? message}) {
    _profile = null;
    _session = null;
    _tokenExpiresAtUtc = null;
    _status = AuthStatus.unauthenticated;
    _errorMessage = message;
    notifyListeners();
  }
}
