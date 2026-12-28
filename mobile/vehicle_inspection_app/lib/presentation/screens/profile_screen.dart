import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/routes/app_routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/sync/pending_sync_counter.dart';
import '../providers/auth_provider.dart';

/// Standalone route wrapper for the inspector profile screen.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Perfil del revisor'),
      ),
      body: const SafeArea(
        child: ProfileContent(),
      ),
    );
  }
}

/// Shows a confirmation dialog before logging out and warns when pending
/// `sync_queue` operations exist (confirming SQLite data is preserved).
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

/// Reusable inspector profile body allowing read-only inspection of identity
/// fields and editing exclusively email and phone via `PATCH /api/v1/auth/me`.
class ProfileContent extends StatefulWidget {
  const ProfileContent({super.key});

  @override
  State<ProfileContent> createState() => _ProfileContentState();
}

class _ProfileContentState extends State<ProfileContent> {
  static final RegExp _emailPattern = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );
  static final RegExp _phonePattern = RegExp(r'^[0-9+()\-\s]{7,20}$');

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();

  String? _syncedProfileKey;
  String? _successMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _syncControllers(String email, String? phone) {
    final key = '$email|${phone ?? ''}';
    if (_syncedProfileKey == key) {
      return;
    }
    _syncedProfileKey = key;
    _emailController.text = email;
    _phoneController.text = phone ?? '';
  }

  Future<void> _saveContact() async {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.isBusy) {
      return;
    }

    setState(() => _successMessage = null);
    authProvider.clearError();

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();

    final trimmedPhone = _phoneController.text.trim();
    final updated = await authProvider.updateProfile(
      email: _emailController.text.trim(),
      phone: trimmedPhone.isEmpty ? null : trimmedPhone,
    );

    if (!mounted) {
      return;
    }

    if (updated) {
      setState(
        () => _successMessage = 'Datos de contacto actualizados correctamente.',
      );
    } else if (authProvider.status == AuthStatus.unauthenticated) {
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.login,
        (_) => false,
      );
    }
  }

  String _initials(String fullName) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return 'RV';
    }
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final profile = authProvider.profile;
    final isBusy = authProvider.isBusy;
    final errorMessage = authProvider.errorMessage;

    if (profile == null) {
      return const Center(
        child: Text(
          'No hay información de perfil disponible.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }

    _syncControllers(profile.email, profile.phone);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: AppColors.primaryDeep,
                      foregroundColor: Colors.white,
                      child: Text(
                        _initials(profile.fullName),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      profile.fullName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Revisor · EP-EMAPA Ambato',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                const Divider(),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  leading: const Icon(
                    Icons.badge_outlined,
                    color: AppColors.secondaryBlue,
                  ),
                  title: const Text(
                    'Cédula (no editable)',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  subtitle: Text(
                    profile.identification,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const Divider(),
                const SizedBox(height: 18),
                const Text(
                  'Datos de contacto',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Puedes actualizar únicamente tu correo electrónico y número telefónico.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                if (_successMessage != null) ...[
                  const SizedBox(height: 14),
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.onlineBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.online.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_outline,
                            color: AppColors.online,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _successMessage!,
                              style: const TextStyle(
                                color: AppColors.online,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (errorMessage != null) ...[
                  const SizedBox(height: 14),
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.dangerBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.dangerBorder),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline,
                            color: AppColors.danger,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              errorMessage,
                              style: const TextStyle(
                                color: AppColors.danger,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const Text(
                  'Correo electrónico',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  key: const Key('profile_email_field'),
                  controller: _emailController,
                  enabled: !isBusy,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    hintText: 'Ingresa tu correo electrónico',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  validator: (value) {
                    final trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty) {
                      return 'El correo electrónico es obligatorio.';
                    }
                    if (trimmed.length > 120 ||
                        !_emailPattern.hasMatch(trimmed)) {
                      return 'Ingresa un correo electrónico válido.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                const Text(
                  'Número telefónico',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  key: const Key('profile_phone_field'),
                  controller: _phoneController,
                  enabled: !isBusy,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    hintText: 'Ingresa tu número telefónico (opcional)',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  validator: (value) {
                    final trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty) {
                      return null;
                    }
                    if (!_phonePattern.hasMatch(trimmed)) {
                      return 'Ingresa un número telefónico válido.';
                    }
                    return null;
                  },
                  onFieldSubmitted: (_) => _saveContact(),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  key: const Key('profile_save_button'),
                  onPressed: isBusy ? null : _saveContact,
                  child: isBusy
                      ? const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            ),
                            SizedBox(width: 12),
                            Text('Guardando…'),
                          ],
                        )
                      : const Text('Guardar cambios'),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  key: const Key('profile_logout_button'),
                  onPressed: isBusy ? null : () => confirmAndLogout(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.danger),
                  ),
                  icon: const Icon(Icons.logout),
                  label: const Text('Cerrar sesión'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
