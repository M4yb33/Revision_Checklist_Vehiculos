import 'dart:async';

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

/// Builds the default production [AuthProvider] with strict in-memory session
/// storage (JWT and profile kept exclusively in RAM, never persisted to disk).
AuthProvider createDefaultAuthProvider({TokenStorage? tokenStorage}) {
  AuthProvider? authProvider;
  final storage = tokenStorage ?? MemoryTokenStorage();
  final apiClient = ApiClient(
    tokenStorage: storage,
    onUnauthorized: () => authProvider?.handleUnauthorized(),
    onPasswordChangeRequired: () => authProvider?.handlePasswordChangeRequired(),
  );
  final repository = AuthRepositoryImpl(
    remoteDataSource: AuthRemoteDataSourceImpl(apiClient: apiClient),
    localDataSource: InMemoryAuthLocalDataSource(tokenStorage: storage),
  );
  authProvider = AuthProvider(
    repository: repository,
    strictSession: true,
  );
  return authProvider;
}

class VehicleInspectionApp extends StatefulWidget {
  const VehicleInspectionApp({
    super.key,
    this.authProvider,
    this.pendingSyncCounter,
    this.syncConnectionProvider,
    this.initialRoute = AppRoutes.splash,
    this.sessionTimeout = const Duration(minutes: 5),
    this.connectivityProbeInterval = const Duration(seconds: 5),
    this.clock,
  });

  final AuthProvider? authProvider;
  final PendingSyncCounter? pendingSyncCounter;
  final SyncConnectionProvider? syncConnectionProvider;
  final String initialRoute;
  final Duration sessionTimeout;

  /// Interval for lightweight backend reachability probes while authenticated.
  /// Pass `null` in tests that do not need periodic background polling.
  final Duration? connectivityProbeInterval;
  final DateTime Function()? clock;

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

  DateTime? _backgroundedAt;
  Timer? _inactivityTimer;
  bool _hadActiveSession = false;

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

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
      _startSessionWatchers();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authProvider.removeListener(_handleAuthStateChanged);
    _stopSessionWatchers();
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
      _backgroundedAt = null;
      _startSessionWatchers();
    } else if (!isActive && _hadActiveSession) {
      _backgroundedAt = null;
      _stopSessionWatchers();
      if (_authProvider.status == AuthStatus.unauthenticated) {
        _redirectToLogin();
      }
    }
    _hadActiveSession = isActive;
  }

  void _startSessionWatchers() {
    _resetInactivityTimer();
    final interval = widget.connectivityProbeInterval;
    if (interval != null && _authProvider.isAuthenticated) {
      _syncConnectionProvider.startMonitoring(
        interval: interval,
        probe: _authProvider.checkBackendReachable,
      );
    }
  }

  void _stopSessionWatchers() {
    _inactivityTimer?.cancel();
    _inactivityTimer = null;
    _syncConnectionProvider.stopMonitoring();
  }

  void _resetInactivityTimer() {
    _inactivityTimer?.cancel();
    if (!_hasActiveSession) {
      return;
    }
    _inactivityTimer = Timer(widget.sessionTimeout, _handleSessionTimeout);
  }

  void _handleSessionTimeout() {
    if (!_hasActiveSession) {
      return;
    }
    _stopSessionWatchers();
    _authProvider.invalidateOnBackground();
    _redirectToLogin();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Never log out on AppLifecycleState.inactive (e.g. system dialogs,
    // permission prompts, notification shade, or autofill overlays).
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (_hasActiveSession) {
        _backgroundedAt ??= _now();
        _stopSessionWatchers();
      }
    } else if (state == AppLifecycleState.resumed) {
      final backgroundedAt = _backgroundedAt;
      _backgroundedAt = null;
      if (_hasActiveSession) {
        if (backgroundedAt != null &&
            _now().difference(backgroundedAt) >= widget.sessionTimeout) {
          _handleSessionTimeout();
        } else {
          _startSessionWatchers();
        }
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
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _resetInactivityTimer(),
        onPointerSignal: (_) => _resetInactivityTimer(),
        child: MaterialApp(
          navigatorKey: _navigatorKey,
          title: 'Revisión de Vehículos',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          initialRoute: widget.initialRoute,
          onGenerateInitialRoutes: (routeName) => [
            AppRoutes.onGenerateRoute(RouteSettings(name: routeName)),
          ],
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
      ),
    );
  }
}
