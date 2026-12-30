import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vehicle_inspection_app/core/network/api_error.dart';
import 'package:vehicle_inspection_app/core/network/api_exception.dart';
import 'package:vehicle_inspection_app/domain/entities/auth_session.dart';
import 'package:vehicle_inspection_app/domain/entities/inspector_profile.dart';
import 'package:vehicle_inspection_app/domain/repositories/auth_repository.dart';
import 'package:vehicle_inspection_app/presentation/providers/auth_provider.dart';

String _buildJwt(DateTime expiresAtUtc) {
  final header = base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}')).replaceAll('=', '');
  final exp = expiresAtUtc.toUtc().millisecondsSinceEpoch ~/ 1000;
  final payload = base64Url
      .encode(utf8.encode('{"sub":"0100000017","uid":1,"role":"INSPECTOR","exp":$exp}'))
      .replaceAll('=', '');
  return '$header.$payload.sig';
}

InspectorProfile _sampleProfile({bool mustChangePassword = false}) {
  return InspectorProfile(
    id: 1,
    identification: '0100000017',
    firstName: 'Carlos Andres',
    lastName: 'Mendoza Paredes',
    email: 'inspector1@empresa.local',
    phone: '0991112233',
    role: 'INSPECTOR',
    active: true,
    mustChangePassword: mustChangePassword,
  );
}

class _FakeAuthRepository implements AuthRepository {
  bool storedToken = false;
  String? storedJwt;
  InspectorProfile? cachedProfile;
  Future<InspectorProfile> Function()? onGetCurrentProfile;
  Future<AuthSession> Function(String identification, String password)? onLogin;
  Future<AuthSession> Function(String currentPassword, String newPassword)?
      onChangePassword;
  Future<void> Function()? onLogoutLocal;
  int logoutCalls = 0;

  @override
  Future<bool> hasStoredToken() async => storedToken || storedJwt != null;

  @override
  Future<String?> getStoredToken() async {
    if (storedJwt != null) return storedJwt;
    if (storedToken) {
      return _buildJwt(DateTime.now().toUtc().add(const Duration(hours: 12)));
    }
    return null;
  }

  @override
  Future<InspectorProfile?> getCachedProfile() async => cachedProfile;

  @override
  Future<InspectorProfile> getCurrentProfile() async {
    if (onGetCurrentProfile != null) {
      return onGetCurrentProfile!();
    }
    return _sampleProfile();
  }

  @override
  Future<InspectorProfile> updateProfile({
    required String email,
    String? phone,
  }) async {
    final updated = _sampleProfile().copyWith(email: email, phone: phone);
    cachedProfile = updated;
    return updated;
  }

  @override
  Future<AuthSession> login({
    required String identification,
    required String password,
  }) async {
    if (onLogin != null) {
      return onLogin!(identification, password);
    }
    final profile = _sampleProfile();
    storedToken = true;
    storedJwt = _buildJwt(DateTime.now().toUtc().add(const Duration(hours: 12)));
    cachedProfile = profile;
    return AuthSession(
      profile: profile,
      status: AuthSessionStatus.authenticated,
      expiresInSeconds: 43200,
    );
  }

  @override
  Future<AuthSession> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (onChangePassword != null) {
      return onChangePassword!(currentPassword, newPassword);
    }
    final profile = _sampleProfile(mustChangePassword: false);
    cachedProfile = profile;
    return AuthSession(
      profile: profile,
      status: AuthSessionStatus.authenticated,
      expiresInSeconds: 43200,
    );
  }

  @override
  Future<void> logoutLocal() async {
    logoutCalls++;
    if (onLogoutLocal != null) {
      await onLogoutLocal!();
    }
    storedToken = false;
    storedJwt = null;
    cachedProfile = null;
  }
}

void main() {
  late _FakeAuthRepository repository;
  late AuthProvider provider;

  setUp(() {
    repository = _FakeAuthRepository();
    provider = AuthProvider(repository: repository);
  });

  group('Session restoration (initialize)', () {
    test('sets unauthenticated when no JWT is stored', () async {
      repository.storedToken = false;

      await provider.initialize();

      expect(provider.status, AuthStatus.unauthenticated);
      expect(provider.profile, isNull);
      expect(provider.isAuthenticated, isFalse);
    });

    test('sets authenticated on online 200 response with mustChangePassword = false', () async {
      repository.storedToken = true;
      repository.onGetCurrentProfile = () async => _sampleProfile();

      await provider.initialize();

      expect(provider.status, AuthStatus.authenticated);
      expect(provider.isAuthenticated, isTrue);
      expect(provider.isOffline, isFalse);
      expect(provider.profile?.identification, '0100000017');
    });

    test('sets passwordChangeRequired on online 200 response with mustChangePassword = true', () async {
      repository.storedToken = true;
      repository.onGetCurrentProfile =
          () async => _sampleProfile(mustChangePassword: true);

      await provider.initialize();

      expect(provider.status, AuthStatus.passwordChangeRequired);
      expect(provider.requiresPasswordChange, isTrue);
      expect(provider.isAuthenticated, isFalse);
    });

    test('allows offlineLimited on real network error when valid cached profile exists', () async {
      repository.storedToken = true;
      repository.cachedProfile = _sampleProfile(mustChangePassword: false);
      repository.onGetCurrentProfile = () async {
        throw const ApiException(
          isNetworkError: true,
          error: ApiError(
            status: 0,
            code: 'NETWORK_ERROR',
            message: 'No se pudo establecer conexión con el servidor.',
          ),
        );
      };

      await provider.initialize();

      expect(provider.status, AuthStatus.offlineLimited);
      expect(provider.isAuthenticated, isTrue);
      expect(provider.isOffline, isTrue);
      expect(provider.profile?.id, 1);
    });

    test('blocks offline access to Home when cached profile requires password change or is missing', () async {
      repository.storedToken = true;
      repository.cachedProfile = _sampleProfile(mustChangePassword: true);
      repository.onGetCurrentProfile = () async {
        throw const ApiException(
          isNetworkError: true,
          error: ApiError(
            status: 0,
            code: 'TIMEOUT',
            message: 'Tiempo de espera agotado al conectar con el servidor.',
          ),
        );
      };

      await provider.initialize();
      expect(provider.status, AuthStatus.passwordChangeRequired);
      expect(provider.isAuthenticated, isFalse);

      // Missing cached profile on network error -> unauthenticated
      repository.cachedProfile = null;
      await provider.initialize();
      expect(provider.status, AuthStatus.unauthenticated);
      expect(provider.isAuthenticated, isFalse);
    });

    test('sets unauthenticated on HTTP 401', () async {
      repository.storedToken = true;
      repository.cachedProfile = _sampleProfile();
      repository.onGetCurrentProfile = () async {
        throw const ApiException(
          error: ApiError(
            status: 401,
            code: 'UNAUTHORIZED',
            message: 'Sesión no válida o expirada.',
          ),
        );
      };

      await provider.initialize();

      expect(provider.status, AuthStatus.unauthenticated);
      expect(provider.profile, isNull);
      expect(provider.errorMessage, 'Sesión no válida o expirada.');
    });

    test('sets passwordChangeRequired on HTTP 403 PASSWORD_CHANGE_REQUIRED', () async {
      repository.storedToken = true;
      repository.cachedProfile = _sampleProfile(mustChangePassword: true);
      repository.onGetCurrentProfile = () async {
        throw const ApiException(
          error: ApiError(
            status: 403,
            code: 'PASSWORD_CHANGE_REQUIRED',
            message: 'Debes cambiar tu contraseña temporal antes de continuar.',
          ),
        );
      };

      await provider.initialize();

      expect(provider.status, AuthStatus.passwordChangeRequired);
      expect(provider.isAuthenticated, isFalse);
    });

    test('does NOT activate offline mode on HTTP 500 or unexpected exceptions', () async {
      repository.storedToken = true;
      repository.cachedProfile = _sampleProfile(mustChangePassword: false);
      repository.onGetCurrentProfile = () async {
        throw const ApiException(
          error: ApiError(
            status: 500,
            code: 'INTERNAL_ERROR',
            message: 'Ocurrió un error interno. Intenta nuevamente.',
          ),
        );
      };

      await provider.initialize();
      expect(provider.status, AuthStatus.unauthenticated);
      expect(provider.isOffline, isFalse);

      repository.onGetCurrentProfile = () async {
        throw StateError('Unexpected configuration error');
      };

      await provider.initialize();
      expect(provider.status, AuthStatus.unauthenticated);
      expect(provider.isOffline, isFalse);
    });
  });

  group('Password change & logout', () {
    test('transitions from passwordChangeRequired to authenticated on success', () async {
      repository.storedToken = true;
      repository.onGetCurrentProfile =
          () async => _sampleProfile(mustChangePassword: true);
      await provider.initialize();
      expect(provider.status, AuthStatus.passwordChangeRequired);

      final changed = await provider.changePassword(
        currentPassword: 'TempPassword1',
        newPassword: 'NewSecurePassword2',
      );

      expect(changed, isTrue);
      expect(provider.status, AuthStatus.authenticated);
      expect(provider.profile?.mustChangePassword, isFalse);
      expect(provider.errorMessage, isNull);
    });

    test('keeps passwordChangeRequired state on HTTP 400 and network errors', () async {
      repository.storedToken = true;
      repository.onGetCurrentProfile =
          () async => _sampleProfile(mustChangePassword: true);
      await provider.initialize();

      repository.onChangePassword = (_, _) async {
        throw const ApiException(
          error: ApiError(
            status: 400,
            code: 'INVALID_CURRENT_PASSWORD',
            message: 'La contraseña actual es incorrecta.',
          ),
        );
      };

      final wrongCurrent = await provider.changePassword(
        currentPassword: 'WrongPassword1',
        newPassword: 'NewSecurePassword2',
      );

      expect(wrongCurrent, isFalse);
      expect(provider.status, AuthStatus.passwordChangeRequired);
      expect(provider.errorMessage, 'La contraseña actual es incorrecta.');

      repository.onChangePassword = (_, _) async {
        throw const ApiException(
          isNetworkError: true,
          error: ApiError(
            status: 0,
            code: 'NETWORK_ERROR',
            message: 'No se pudo establecer conexión con el servidor.',
          ),
        );
      };

      final offlineAttempt = await provider.changePassword(
        currentPassword: 'TempPassword1',
        newPassword: 'NewSecurePassword2',
      );

      expect(offlineAttempt, isFalse);
      expect(provider.status, AuthStatus.passwordChangeRequired);
    });

    test('logout clears state and deduplicates concurrent 401 unauthorized callbacks', () async {
      repository.storedToken = true;
      repository.onGetCurrentProfile = () async => _sampleProfile();
      await provider.initialize();
      expect(provider.status, AuthStatus.authenticated);

      final gate = Completer<void>();
      repository.onLogoutLocal = () => gate.future;

      final first = provider.handleUnauthorized();
      final second = provider.handleUnauthorized();
      final third = provider.logout();

      gate.complete();
      await Future.wait([first, second, third]);

      expect(repository.logoutCalls, 1);
      expect(provider.status, AuthStatus.unauthenticated);
      expect(provider.profile, isNull);
      expect(provider.session, isNull);
    });

    test('strictSession always forces login on initialize and invalidateOnBackground clears session immediately', () async {
      repository.storedToken = true;
      repository.cachedProfile = _sampleProfile();
      final strictProvider = AuthProvider(
        repository: repository,
        strictSession: true,
      );

      await strictProvider.initialize();
      expect(strictProvider.status, AuthStatus.unauthenticated);
      expect(strictProvider.profile, isNull);

      await strictProvider.login(
        identification: '0100000017',
        password: 'Password1',
      );
      expect(strictProvider.status, AuthStatus.authenticated);

      await strictProvider.invalidateOnBackground();
      expect(strictProvider.status, AuthStatus.unauthenticated);
      expect(strictProvider.profile, isNull);
      expect(strictProvider.session, isNull);
    });
  });

  group('JWT exp validation and offline expiration control', () {
    test('rejects and deletes expired JWT during initialize even offline', () async {
      final now = DateTime.utc(2026, 12, 29, 15, 0, 0);
      var remoteCalled = false;
      repository.storedJwt = _buildJwt(now.subtract(const Duration(minutes: 5)));
      repository.cachedProfile = _sampleProfile(mustChangePassword: false);
      repository.onGetCurrentProfile = () async {
        remoteCalled = true;
        throw const ApiException(
          isNetworkError: true,
          error: ApiError(
            status: 0,
            code: 'NETWORK_ERROR',
            message: 'Sin conexión.',
          ),
        );
      };

      final timedProvider = AuthProvider(
        repository: repository,
        clock: () => now,
      );

      await timedProvider.initialize();

      expect(remoteCalled, isFalse);
      expect(repository.logoutCalls, 1);
      expect(repository.storedJwt, isNull);
      expect(timedProvider.status, AuthStatus.unauthenticated);
      expect(timedProvider.isAuthenticated, isFalse);
      expect(timedProvider.errorMessage, contains('expirada'));
    });

    test('rejects malformed JWT without exp claim during initialize', () async {
      repository.storedJwt = 'not-a-valid-jwt';
      repository.cachedProfile = _sampleProfile(mustChangePassword: false);

      await provider.initialize();

      expect(repository.logoutCalls, 1);
      expect(provider.status, AuthStatus.unauthenticated);
      expect(provider.isAuthenticated, isFalse);
    });

    test('logs out when JWT expires during offline usage (checkSessionExpiration)', () async {
      var currentTime = DateTime.utc(2026, 12, 29, 12, 0, 0);
      final expiresAt = currentTime.add(const Duration(hours: 1));
      repository.storedJwt = _buildJwt(expiresAt);
      repository.cachedProfile = _sampleProfile(mustChangePassword: false);
      repository.onGetCurrentProfile = () async {
        throw const ApiException(
          isNetworkError: true,
          error: ApiError(
            status: 0,
            code: 'NETWORK_ERROR',
            message: 'Sin conexión.',
          ),
        );
      };

      final timedProvider = AuthProvider(
        repository: repository,
        clock: () => currentTime,
      );

      await timedProvider.initialize();
      expect(timedProvider.status, AuthStatus.offlineLimited);
      expect(timedProvider.isAuthenticated, isTrue);

      // Still valid 30 minutes later.
      currentTime = currentTime.add(const Duration(minutes: 30));
      expect(await timedProvider.checkSessionExpiration(), isFalse);
      expect(timedProvider.status, AuthStatus.offlineLimited);

      // Advance clock past exp -> must clear JWT and force unauthenticated.
      currentTime = expiresAt.add(const Duration(seconds: 1));
      expect(await timedProvider.checkSessionExpiration(), isTrue);
      expect(repository.logoutCalls, 1);
      expect(repository.storedJwt, isNull);
      expect(timedProvider.status, AuthStatus.unauthenticated);
      expect(timedProvider.profile, isNull);
    });

    test('checkBackendReachable promotes offlineLimited to authenticated when connection returns', () async {
      final now = DateTime.utc(2026, 12, 29, 12, 0, 0);
      repository.storedJwt = _buildJwt(now.add(const Duration(hours: 6)));
      repository.cachedProfile = _sampleProfile(mustChangePassword: false);
      var online = false;
      repository.onGetCurrentProfile = () async {
        if (!online) {
          throw const ApiException(
            isNetworkError: true,
            error: ApiError(
              status: 0,
              code: 'NETWORK_ERROR',
              message: 'Sin conexión.',
            ),
          );
        }
        return _sampleProfile(mustChangePassword: false);
      };

      final timedProvider = AuthProvider(
        repository: repository,
        clock: () => now,
      );

      await timedProvider.initialize();
      expect(timedProvider.status, AuthStatus.offlineLimited);

      // Still offline -> keeps session alive, returns false.
      expect(await timedProvider.checkBackendReachable(), isFalse);
      expect(timedProvider.status, AuthStatus.offlineLimited);
      expect(repository.logoutCalls, 0);

      // Connection returns -> promotes to authenticated.
      online = true;
      expect(await timedProvider.checkBackendReachable(), isTrue);
      expect(timedProvider.status, AuthStatus.authenticated);
      expect(timedProvider.isOffline, isFalse);
    });

    test('checkBackendReachable logs out on HTTP 401 and preserves session on network error', () async {
      final now = DateTime.utc(2026, 12, 29, 12, 0, 0);
      repository.storedJwt = _buildJwt(now.add(const Duration(hours: 6)));
      repository.onGetCurrentProfile = () async => _sampleProfile();

      final timedProvider = AuthProvider(
        repository: repository,
        clock: () => now,
      );
      await timedProvider.initialize();
      expect(timedProvider.status, AuthStatus.authenticated);

      // Network error -> does NOT log out.
      repository.onGetCurrentProfile = () async {
        throw const ApiException(
          isNetworkError: true,
          error: ApiError(
            status: 0,
            code: 'NETWORK_ERROR',
            message: 'Sin conexión.',
          ),
        );
      };
      expect(await timedProvider.checkBackendReachable(), isFalse);
      expect(timedProvider.status, AuthStatus.authenticated);
      expect(repository.logoutCalls, 0);

      // Backend 401 -> backend was reachable (true) and session is cleared.
      repository.onGetCurrentProfile = () async {
        throw const ApiException(
          error: ApiError(
            status: 401,
            code: 'UNAUTHORIZED',
            message: 'Sesión no válida o expirada.',
          ),
        );
      };
      expect(await timedProvider.checkBackendReachable(), isTrue);
      expect(timedProvider.status, AuthStatus.unauthenticated);
      expect(repository.logoutCalls, 1);
    });
  });
}
