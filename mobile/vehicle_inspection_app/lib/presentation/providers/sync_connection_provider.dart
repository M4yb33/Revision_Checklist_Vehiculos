import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/network/api_exception.dart';
import '../../core/sync/pending_sync_counter.dart';
import '../../domain/repositories/auth_repository.dart';

/// Real backend connectivity and synchronization state shown in the top bar.
enum ConnectionSyncStatus {
  connected,
  reconnected,
  offline,
  pendingSync,
  syncing,
  syncError,
}

/// Tracks real backend availability and pending local `sync_queue` operations.
///
/// Probing the backend (instead of checking only Wi-Fi/network interface state)
/// ensures both internet loss and an unreachable API server are detected.
/// Network errors transition the banner to `offline` without closing the session.
class SyncConnectionProvider extends ChangeNotifier {
  SyncConnectionProvider({
    required PendingSyncCounter pendingSyncCounter,
    Future<bool> Function()? backendProbe,
    Duration reconnectedDuration = const Duration(seconds: 2),
  })  : _pendingSyncCounter = pendingSyncCounter,
        _backendProbe = backendProbe,
        _reconnectedDuration = reconnectedDuration;

  final PendingSyncCounter _pendingSyncCounter;
  final Future<bool> Function()? _backendProbe;
  final Duration _reconnectedDuration;

  ConnectionSyncStatus _status = ConnectionSyncStatus.connected;
  int _pendingCount = 0;
  String? _lastError;
  bool _isBackendReachable = true;
  bool _isProbing = false;
  bool _disposed = false;

  Timer? _reconnectedTimer;
  Timer? _probeTimer;

  ConnectionSyncStatus get status => _status;
  int get pendingCount => _pendingCount;
  String? get lastError => _lastError;
  bool get isBackendReachable => _isBackendReachable;

  /// Top bar is strictly conditional: hidden when online with 0 pending items.
  bool get shouldShowBar => _status != ConnectionSyncStatus.connected;

  /// Starts periodic backend reachability checks while authenticated in foreground.
  void startMonitoring({
    required Duration interval,
    Future<bool> Function()? probe,
  }) {
    stopMonitoring();
    _probeTimer = Timer.periodic(interval, (_) {
      refresh(probeOverride: probe);
    });
  }

  /// Stops periodic backend reachability checks (e.g. when backgrounded or logged out).
  void stopMonitoring() {
    _probeTimer?.cancel();
    _probeTimer = null;
  }

  /// Probes backend availability and refreshes the pending `sync_queue` count.
  Future<void> refresh({
    AuthRepository? authRepository,
    Future<bool> Function()? probeOverride,
  }) async {
    if (_isProbing || _disposed) {
      return;
    }
    _isProbing = true;
    try {
      final previousReachable = _isBackendReachable;
      _pendingCount = await _pendingSyncCounter.countPending();

      final probe = _backendProbe ?? probeOverride;
      if (probe != null) {
        _isBackendReachable = await probe();
      } else if (authRepository != null) {
        try {
          await authRepository.getCurrentProfile();
          _isBackendReachable = true;
        } on ApiException catch (e) {
          _isBackendReachable = !e.isNetworkError;
        } catch (_) {
          _isBackendReachable = false;
        }
      }

      if (_disposed) {
        return;
      }

      _applyReachabilityTransition(previousReachable, _isBackendReachable);
      notifyListeners();
    } finally {
      _isProbing = false;
    }
  }

  void setSyncing() {
    _reconnectedTimer?.cancel();
    _lastError = null;
    _status = ConnectionSyncStatus.syncing;
    notifyListeners();
  }

  void setSyncError(String message) {
    _reconnectedTimer?.cancel();
    _lastError = message;
    _status = ConnectionSyncStatus.syncError;
    notifyListeners();
  }

  void setBackendReachable(bool reachable) {
    final previousReachable = _isBackendReachable;
    _isBackendReachable = reachable;
    _applyReachabilityTransition(previousReachable, reachable);
    notifyListeners();
  }

  Future<void> refreshPendingOnly() async {
    _pendingCount = await _pendingSyncCounter.countPending();
    if (_disposed) {
      return;
    }
    if (_status != ConnectionSyncStatus.reconnected) {
      _recomputeStatus();
    }
    notifyListeners();
  }

  /// Updates connection state on reachability changes.
  ///
  /// When recovering from an unreachable state, briefly shows `reconnected`
  /// ("Conexión restablecida") for [_reconnectedDuration] before settling into
  /// either `pendingSync` or hidden `connected`.
  void _applyReachabilityTransition(bool wasReachable, bool isNowReachable) {
    if (!wasReachable && isNowReachable && _status != ConnectionSyncStatus.syncing) {
      _reconnectedTimer?.cancel();
      _status = ConnectionSyncStatus.reconnected;
      _reconnectedTimer = Timer(_reconnectedDuration, () {
        if (_disposed) {
          return;
        }
        _recomputeStatus();
        notifyListeners();
      });
      return;
    }

    if (!isNowReachable) {
      _reconnectedTimer?.cancel();
    }

    if (_status != ConnectionSyncStatus.reconnected) {
      _recomputeStatus();
    }
  }

  void _recomputeStatus() {
    if (_status == ConnectionSyncStatus.syncing) {
      return;
    }
    if (!_isBackendReachable) {
      _status = ConnectionSyncStatus.offline;
    } else if (_lastError != null) {
      _status = ConnectionSyncStatus.syncError;
    } else if (_pendingCount > 0) {
      _status = ConnectionSyncStatus.pendingSync;
    } else {
      _status = ConnectionSyncStatus.connected;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _probeTimer?.cancel();
    _reconnectedTimer?.cancel();
    super.dispose();
  }
}
