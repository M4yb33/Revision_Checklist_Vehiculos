import 'package:flutter/foundation.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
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
class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required AuthRepository repository,
    bool strictSession = false,
  })  : _repository = repository,
        _strictSession = strictSession,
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

  AuthStatus _status;
  InspectorProfile? _profile;
  AuthSession? _session;
  String? _errorMessage;
  bool _isBusy = false;
  Future<void>? _logoutFuture;

  AuthStatus get status => _status;
  InspectorProfile? get profile => _profile;
  AuthSession? get session => _session;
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
  /// When [strictSession] is enabled, any previous in-memory token is discarded
  /// and the user must always authenticate again (no automatic offline restore).
  Future<void> initialize() async {
    _status = AuthStatus.loading;
    _errorMessage = null;
    notifyListeners();

    if (_strictSession) {
      await _repository.logoutLocal();
      _setUnauthenticated();
      return;
    }

    final hasToken = await _repository.hasStoredToken();
    if (!hasToken) {
      _setUnauthenticated();
      return;
    }

    try {
      final liveProfile = await _repository.getCurrentProfile();
      _applyOnlineProfile(liveProfile);
    } on ApiException catch (e) {
      await _handleRestoreApiException(e);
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
      _applySession(session);
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _status = AuthStatus.unauthenticated;
      _profile = null;
      _session = null;
      return false;
    } catch (_) {
      _errorMessage = _unexpectedErrorMessage;
      _status = AuthStatus.unauthenticated;
      _profile = null;
      _session = null;
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Refreshes the authenticated inspector profile from PostgreSQL.
  Future<bool> refreshProfile() async {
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
      _applySession(updatedSession, notify: false);
      return !updatedSession.requiresPasswordChange;
    } on ApiException catch (e) {
      if (e.status == 401) {
        await handleUnauthorized(message: e.message);
      } else {
        // Keep current session state on HTTP 400 (e.g. INVALID_CURRENT_PASSWORD,
        // VALIDATION_ERROR) or network errors so the user can fix the form.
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

  /// Synchronously invalidates the active in-memory session when the app leaves
  /// the foreground so no protected screen can remain visible on resume.
  ///
  /// Preserves all SQLite operational tables and `sync_queue`.
  Future<void> invalidateOnBackground() {
    _profile = null;
    _session = null;
    _status = AuthStatus.unauthenticated;
    _errorMessage = null;
    notifyListeners();
    return logout();
  }

  /// Clears local authentication data while preserving SQLite data and `sync_queue`.
  ///
  /// Concurrent calls share the same in-flight future to prevent duplicate logouts.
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

  /// Lightweight connectivity check against the backend while a session is active.
  ///
  /// Returns `true` when the server responds (even with an HTTP error), and
  /// `false` only on real network/timeout errors—preserving the active session.
  Future<bool> checkBackendReachable() async {
    if (!isAuthenticated) {
      return true;
    }
    try {
      await _repository.getCurrentProfile();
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

  Future<void> _handleRestoreApiException(ApiException exception) async {
    if (exception.isNetworkError) {
      final cached = await _repository.getCachedProfile();
      if (cached != null && !cached.mustChangePassword) {
        _profile = cached;
        _session = AuthSession(
          profile: cached,
          status: AuthSessionStatus.offlineLimited,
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
      expiresAt: _session?.expiresAt,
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
    _session = session;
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
    _status = AuthStatus.unauthenticated;
    _errorMessage = message;
    notifyListeners();
  }
}
