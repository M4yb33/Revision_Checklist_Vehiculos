import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/sync_connection_provider.dart';

/// Conditional top banner for backend connectivity and synchronization status.
///
/// Hidden on public screens (Splash/Login/ChangePassword) and when online with
/// zero pending `sync_queue` items. Displays a clear Spanish status strip when
/// offline, when pending items exist, while syncing, on sync error, or for
/// 2 seconds after connectivity returns ("Conexión restablecida").
class GlobalStatusBar extends StatelessWidget {
  const GlobalStatusBar({super.key, this.onTapSync});

  final VoidCallback? onTapSync;

  @override
  Widget build(BuildContext context) {
    final authStatus =
        context.select<AuthProvider, AuthStatus>((p) => p.status);
    if (authStatus != AuthStatus.authenticated &&
        authStatus != AuthStatus.offlineLimited) {
      return const SizedBox.shrink();
    }

    final syncProvider = context.watch<SyncConnectionProvider>();
    final effectiveStatus = authStatus == AuthStatus.offlineLimited
        ? ConnectionSyncStatus.offline
        : syncProvider.status;
    final pendingCount = syncProvider.pendingCount;

    if (effectiveStatus == ConnectionSyncStatus.connected &&
        pendingCount == 0) {
      return const SizedBox.shrink();
    }

    final (IconData icon, String label, Color bg, Color fg) =
        switch (effectiveStatus) {
      ConnectionSyncStatus.connected => (
          LucideIcons.cloudUpload,
          'Sincronización pendiente ($pendingCount)',
          AppColors.infoBg,
          AppColors.primaryDeep,
        ),
      ConnectionSyncStatus.reconnected => (
          LucideIcons.circleCheck,
          'Conexión restablecida',
          AppColors.onlineBg,
          AppColors.online,
        ),
      ConnectionSyncStatus.offline => (
          LucideIcons.wifiOff,
          pendingCount > 0
              ? 'Sin conexión · $pendingCount pendiente${pendingCount == 1 ? '' : 's'}'
              : 'Sin conexión',
          AppColors.offlineBg,
          AppColors.offline,
        ),
      ConnectionSyncStatus.pendingSync => (
          LucideIcons.cloudUpload,
          'Sincronización pendiente ($pendingCount)',
          AppColors.infoBg,
          AppColors.primaryDeep,
        ),
      ConnectionSyncStatus.syncing => (
          LucideIcons.refreshCw,
          'Sincronizando…',
          AppColors.infoBg,
          AppColors.secondaryBlue,
        ),
      ConnectionSyncStatus.syncError => (
          LucideIcons.circleAlert,
          syncProvider.lastError ?? 'Error de sincronización',
          AppColors.dangerBg,
          AppColors.danger,
        ),
    };

    return Material(
      color: bg,
      child: SafeArea(
        bottom: false,
        child: InkWell(
          key: const Key('global_connection_status_bar'),
          onTap: effectiveStatus == ConnectionSyncStatus.reconnected
              ? null
              : onTapSync,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: fg.withValues(alpha: 0.2)),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (effectiveStatus == ConnectionSyncStatus.syncing)
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(fg),
                    ),
                  )
                else
                  Icon(icon, size: 15, color: fg),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.15,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
