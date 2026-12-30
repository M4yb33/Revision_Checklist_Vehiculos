import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/routes/app_routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/sync/pending_sync_counter.dart';
import '../providers/auth_provider.dart';

/// Shared logout confirmation flow used from any primary tab header.
///
/// Inspects SQLite `sync_queue` via [PendingSyncCounter], warns when pending
/// operations exist while reassuring that local data is preserved, clears only
/// in-memory auth state on confirmation, and resets navigation to [AppRoutes.login].
Future<void> confirmAndLogout(BuildContext context) async {
  final counter = context.read<PendingSyncCounter>();
  final pendingCount = await counter.countPending();

  if (!context.mounted) {
    return;
  }

  final message = pendingCount > 0
      ? 'Tienes $pendingCount ${pendingCount == 1 ? 'operación pendiente' : 'operaciones pendientes'} de sincronización. Al cerrar sesión, tus datos locales y la cola de sincronización se conservarán en el dispositivo.'
      : '¿Deseas cerrar tu sesión en este dispositivo? Los datos locales guardados se conservarán.';

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog.adaptive(
        title: const Text('Cerrar sesión'),
        content: Text(message),
        actions: [
          TextButton(
            key: const Key('cancel_logout_button'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            key: const Key('profile_confirm_logout_button'),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      );
    },
  );

  if (confirmed != true || !context.mounted) {
    return;
  }

  await context.read<AuthProvider>().logout();
  if (!context.mounted) {
    return;
  }

  Navigator.of(context).pushNamedAndRemoveUntil(
    AppRoutes.login,
    (_) => false,
  );
}
