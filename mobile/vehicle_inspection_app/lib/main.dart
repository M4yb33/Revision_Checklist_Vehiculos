import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app/routes/app_routes.dart';
import 'app/theme/app_theme.dart';
import 'core/network/api_client.dart';
import 'core/storage/secure_token_storage.dart';
import 'core/sync/pending_sync_counter.dart';
import 'data/datasources/local/auth_local_datasource.dart';
import 'data/datasources/remote/auth_remote_datasource.dart';
import 'data/repositories/auth_repository_impl.dart';
import 'presentation/providers/auth_provider.dart';
import 'presentation/providers/sync_connection_provider.dart';
import 'presentation/widgets/global_status_bar.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VehicleInspectionApp());
}

/// Default production [TokenStorage] backed by `flutter_secure_storage`
/// (Android Keystore / iOS Keychain). Never stores passwords.
TokenStorage createDefaultTokenStorage() => SecureTokenStorage();

/// Builds the default production [AuthProvider] wired to [SecureTokenStorage]
/// and [AuthLocalDataSourceImpl] so valid JWT sessions restore across restarts
/// (online and offline) while enforcing local `exp` expiration and backend 401s.
AuthProvider createDefaultAuthProvider({
  TokenStorage? tokenStorage,
  AuthLocalDataSource? localDataSource,
  DateTime Function()? clock,
  bool strictSession = false,
}) {
  AuthProvider? authProvider;
  final storage = tokenStorage ?? createDefaultTokenStorage();
  final local =
      localDataSource ?? AuthLocalDataSourceImpl(tokenStorage: storage);
  final apiClient = ApiClient(
    tokenStorage: storage,
    onUnauthorized: () => authProvider?.handleUnauthorized(),
    onPasswordChangeRequired: () => authProvider?.handlePasswordChangeRequired(),
  );
  final repository = AuthRepositoryImpl(
    remoteDataSource: AuthRemoteDataSourceImpl(apiClient: apiClient),
    localDataSource: local,
    clock: clock,
  );
  authProvider = AuthProvider(
    repository: repository,
    strictSession: strictSession,
    clock: clock,
  );
  return authProvider;
}

/// Root application widget that wires global providers, route protection,
/// lifecycle-aware session expiration checks, and the top [GlobalStatusBar].
class VehicleInspectionApp extends StatefulWidget {
  const VehicleInspectionApp({
    super.key,
    this.authProvider,
    this.pendingSyncCounter,
    this.syncConnectionProvider,
    this.initialRoute = AppRoutes.splash,
    this.connectivityProbeInterval = const Duration(seconds: 5),
  });

  final AuthProvider? authProvider;
  final PendingSyncCounter? pendingSyncCounter;
  final SyncConnectionProvider? syncConnectionProvider;
  final String initialRoute;

  /// Interval for lightweight backend reachability & expiration probes while authenticated.
  /// Pass `null` in tests that do not need periodic background polling.
  final Duration? connectivityProbeInterval;

  @override
  State<VehicleInspectionApp> createState() => _VehicleInspectionAppState();
}

class _VehicleInspectionAppState extends State<VehicleInspectionApp>
    with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();

  late final AuthProvider _authProvider;
  late final bool _ownsAuthProvider;
  late final PendingSyncCounter _pendingSyncCounter;
  late final SyncConnectionProvider _syncConnectionProvider;
  late final bool _ownsSyncProvider;

  bool _hadActiveSession = false;

  bool get _hasActiveSession =>
      _authProvider.status == AuthStatus.authenticated ||
      _authProvider.status == AuthStatus.offlineLimited ||
      _authProvider.status == AuthStatus.passwordChangeRequired;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _ownsAuthProvider = widget.authProvider == null;
    _authProvider = widget.authProvider ?? createDefaultAuthProvider();
    _pendingSyncCounter = widget.pendingSyncCounter ?? PendingSyncCounter();
    _ownsSyncProvider = widget.syncConnectionProvider == null;
    _syncConnectionProvider = widget.syncConnectionProvider ??
        SyncConnectionProvider(pendingSyncCounter: _pendingSyncCounter);

    _hadActiveSession = _hasActiveSession;
    _authProvider.addListener(_handleAuthStateChanged);
    if (_hasActiveSession) {
      _startConnectivityMonitoring();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authProvider.removeListener(_handleAuthStateChanged);
    _syncConnectionProvider.stopMonitoring();
    if (_ownsAuthProvider) {
      _authProvider.dispose();
    }
    if (_ownsSyncProvider) {
      _syncConnectionProvider.dispose();
    }
    super.dispose();
  }

  void _handleAuthStateChanged() {
    final isActive = _hasActiveSession;
    if (isActive && !_hadActiveSession) {
      _startConnectivityMonitoring();
    } else if (!isActive && _hadActiveSession) {
      _syncConnectionProvider.stopMonitoring();
      if (_authProvider.status == AuthStatus.unauthenticated) {
        _redirectToLogin();
      }
    }
    _hadActiveSession = isActive;
  }

  void _startConnectivityMonitoring() {
    final interval = widget.connectivityProbeInterval;
    if (interval != null && _authProvider.isAuthenticated) {
      _syncConnectionProvider.startMonitoring(
        interval: interval,
        probe: _authProvider.checkBackendReachable,
      );
    }
  }

  /// Stops periodic backend polling while backgrounded/hidden to avoid wasted
  /// requests. On resume, checks local JWT `exp` immediately without forcing
  /// logout if the token is still valid, then resumes polling.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Preserve active session across background transitions while the JWT is
    // still valid; verify local expiration immediately on resume.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _syncConnectionProvider.stopMonitoring();
    } else if (state == AppLifecycleState.resumed) {
      if (_hasActiveSession) {
        _authProvider.checkSessionExpiration().then((expired) {
          if (!expired && mounted && _hasActiveSession) {
            _startConnectivityMonitoring();
          }
        });
      }
    }
  }

  void _redirectToLogin() {
    final nav = _navigatorKey.currentState;
    if (nav == null) {
      return;
    }
    nav.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: _authProvider),
        Provider<PendingSyncCounter>.value(value: _pendingSyncCounter),
        ChangeNotifierProvider<SyncConnectionProvider>.value(
          value: _syncConnectionProvider,
        ),
      ],
      child: MaterialApp(
        navigatorKey: _navigatorKey,
        title: 'Revisión de Vehículos',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        initialRoute: widget.initialRoute,
        onGenerateInitialRoutes: (routeName) {
          // Never allow a protected route to render before authentication is verified.
          String targetRoute = routeName;
          if (!AppRoutes.isPublicRoute(routeName) &&
              !_authProvider.isAuthenticated &&
              !_authProvider.requiresPasswordChange) {
            targetRoute = _authProvider.status == AuthStatus.initial
                ? AppRoutes.splash
                : AppRoutes.login;
          }
          return [
            AppRoutes.onGenerateRoute(RouteSettings(name: targetRoute)),
          ];
        },
        onGenerateRoute: AppRoutes.onGenerateRoute,
        builder: (context, child) {
          return Column(
            children: [
              GlobalStatusBar(
                onTapSync: () =>
                    _navigatorKey.currentState?.pushNamed(AppRoutes.sync),
              ),
              Expanded(child: child ?? const SizedBox.shrink()),
            ],
          );
        },
      ),
    );
  }
}
