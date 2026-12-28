import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app/routes/app_routes.dart';
import '../../app/theme/app_theme.dart';
import '../providers/auth_provider.dart';

/// Mandatory first-login password change screen using uniform Lucide icons.
///
/// Enforces the exact password policy validated by the backend (`AuthService.changePassword`)
/// and only navigates to [AppRoutes.home] after the backend confirms `mustChangePassword == false`.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    _currentPasswordController.addListener(_onPasswordChanged);
    _newPasswordController.addListener(_onPasswordChanged);
  }

  @override
  void dispose() {
    _currentPasswordController.removeListener(_onPasswordChanged);
    _newPasswordController.removeListener(_onPasswordChanged);
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _onPasswordChanged() {
    setState(() {});
  }

  bool get _hasValidLength {
    final value = _newPasswordController.text;
    return value.length >= 8 && value.length <= 72;
  }

  bool get _hasNoWhitespace {
    final value = _newPasswordController.text;
    return value.isNotEmpty && !RegExp(r'\s').hasMatch(value);
  }

  bool get _hasUppercase =>
      RegExp(r'[A-Z]').hasMatch(_newPasswordController.text);

  bool get _hasLowercase =>
      RegExp(r'[a-z]').hasMatch(_newPasswordController.text);

  bool get _hasDigit => RegExp(r'\d').hasMatch(_newPasswordController.text);

  bool get _differsFromCurrent {
    final newPwd = _newPasswordController.text;
    final currentPwd = _currentPasswordController.text;
    return newPwd.isNotEmpty && newPwd != currentPwd;
  }

  String? _validateNewPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Ingresa la nueva contraseña.';
    }
    if (value.length < 8 || value.length > 72) {
      return 'Debe tener entre 8 y 72 caracteres.';
    }
    if (RegExp(r'\s').hasMatch(value)) {
      return 'La nueva contraseña no puede contener espacios.';
    }
    if (!RegExp(r'[A-Z]').hasMatch(value)) {
      return 'Debe incluir al menos una letra mayúscula.';
    }
    if (!RegExp(r'[a-z]').hasMatch(value)) {
      return 'Debe incluir al menos una letra minúscula.';
    }
    if (!RegExp(r'\d').hasMatch(value)) {
      return 'Debe incluir al menos un número.';
    }
    if (value == _currentPasswordController.text) {
      return 'La nueva contraseña debe ser diferente a la contraseña actual.';
    }
    return null;
  }

  Future<void> _submit() async {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.isBusy) {
      return;
    }

    authProvider.clearError();
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();

    final success = await authProvider.changePassword(
      currentPassword: _currentPasswordController.text,
      newPassword: _newPasswordController.text,
    );

    if (!mounted) {
      return;
    }

    if (success &&
        !authProvider.requiresPasswordChange &&
        authProvider.profile?.mustChangePassword == false) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.home);
    } else if (authProvider.status == AuthStatus.unauthenticated) {
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.login,
        (_) => false,
      );
    }
  }

  Future<void> _logout() async {
    final authProvider = context.read<AuthProvider>();
    await authProvider.logout();
    if (!mounted) {
      return;
    }
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.login,
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final isBusy = authProvider.isBusy;
    final errorMessage = authProvider.errorMessage;
    final mandatory = authProvider.requiresPasswordChange;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return PopScope(
      canPop: !mandatory,
      child: Scaffold(
        appBar: AppBar(
          title: const Row(
            children: [
              Icon(LucideIcons.keyRound, size: 20, color: Colors.white),
              SizedBox(width: 10),
              Text('Cambiar contraseña'),
            ],
          ),
          automaticallyImplyLeading: !mandatory,
          actions: [
            if (mandatory)
              TextButton.icon(
                onPressed: isBusy ? null : _logout,
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                icon: const Icon(LucideIcons.logOut, size: 18),
                label: const Text('Salir'),
              ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.infoBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.waterAccent.withValues(alpha: 0.45),
                          ),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              LucideIcons.shieldCheck,
                              color: AppColors.primaryDeep,
                              size: 20,
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Por seguridad, debes reemplazar tu contraseña temporal antes de continuar.',
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 14,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (errorMessage != null) ...[
                        const SizedBox(height: 16),
                        Semantics(
                          liveRegion: true,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.dangerBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.dangerBorder),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  LucideIcons.circleAlert,
                                  color: AppColors.danger,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    errorMessage,
                                    style: const TextStyle(
                                      color: AppColors.danger,
                                      fontSize: 14,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      const Text(
                        'Contraseña temporal actual',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        key: const Key('change_current_password_field'),
                        controller: _currentPasswordController,
                        enabled: !isBusy,
                        obscureText: _obscureCurrent,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: InputDecoration(
                          hintText: 'Ingresa tu contraseña temporal',
                          prefixIcon: const Icon(
                            LucideIcons.lock,
                            size: 20,
                            color: AppColors.textSecondary,
                          ),
                          suffixIcon: _PasswordVisibilityButton(
                            obscure: _obscureCurrent,
                            enabled: !isBusy,
                            reduceMotion: reduceMotion,
                            tooltip: _obscureCurrent
                                ? 'Mostrar contraseña actual'
                                : 'Ocultar contraseña actual',
                            onPressed: () => setState(
                              () => _obscureCurrent = !_obscureCurrent,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Ingresa tu contraseña actual.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Nueva contraseña',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        key: const Key('change_new_password_field'),
                        controller: _newPasswordController,
                        enabled: !isBusy,
                        obscureText: _obscureNew,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: InputDecoration(
                          hintText: 'Crea una nueva contraseña',
                          prefixIcon: const Icon(
                            LucideIcons.keyRound,
                            size: 20,
                            color: AppColors.textSecondary,
                          ),
                          suffixIcon: _PasswordVisibilityButton(
                            obscure: _obscureNew,
                            enabled: !isBusy,
                            reduceMotion: reduceMotion,
                            tooltip: _obscureNew
                                ? 'Mostrar nueva contraseña'
                                : 'Ocultar nueva contraseña',
                            onPressed: () =>
                                setState(() => _obscureNew = !_obscureNew),
                          ),
                        ),
                        validator: _validateNewPassword,
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Confirmar nueva contraseña',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        key: const Key('change_confirm_password_field'),
                        controller: _confirmPasswordController,
                        enabled: !isBusy,
                        obscureText: _obscureConfirm,
                        textInputAction: TextInputAction.done,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: InputDecoration(
                          hintText: 'Repite tu nueva contraseña',
                          prefixIcon: const Icon(
                            LucideIcons.circleCheck,
                            size: 20,
                            color: AppColors.textSecondary,
                          ),
                          suffixIcon: _PasswordVisibilityButton(
                            obscure: _obscureConfirm,
                            enabled: !isBusy,
                            reduceMotion: reduceMotion,
                            tooltip: _obscureConfirm
                                ? 'Mostrar confirmación'
                                : 'Ocultar confirmación',
                            onPressed: () => setState(
                              () => _obscureConfirm = !_obscureConfirm,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Confirma tu nueva contraseña.';
                          }
                          if (value != _newPasswordController.text) {
                            return 'Las contraseñas no coinciden.';
                          }
                          return null;
                        },
                        onFieldSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Requisitos de la nueva contraseña',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            _RequirementRow(
                              label: 'Entre 8 y 72 caracteres',
                              met: _hasValidLength,
                            ),
                            _RequirementRow(
                              label: 'Sin espacios',
                              met: _hasNoWhitespace,
                            ),
                            _RequirementRow(
                              label: 'Al menos una letra mayúscula',
                              met: _hasUppercase,
                            ),
                            _RequirementRow(
                              label: 'Al menos una letra minúscula',
                              met: _hasLowercase,
                            ),
                            _RequirementRow(
                              label: 'Al menos un número',
                              met: _hasDigit,
                            ),
                            _RequirementRow(
                              label: 'Diferente a la contraseña actual',
                              met: _differsFromCurrent,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        key: const Key('change_password_submit_button'),
                        onPressed: isBusy ? null : _submit,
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
                                  Text('Actualizando…'),
                                ],
                              )
                            : const Text('Actualizar contraseña'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PasswordVisibilityButton extends StatelessWidget {
  const _PasswordVisibilityButton({
    required this.obscure,
    required this.enabled,
    required this.reduceMotion,
    required this.tooltip,
    required this.onPressed,
  });

  final bool obscure;
  final bool enabled;
  final bool reduceMotion;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      tooltip: tooltip,
      onPressed: enabled ? onPressed : null,
      icon: AnimatedSwitcher(
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 160),
        child: Icon(
          obscure ? LucideIcons.eye : LucideIcons.eyeOff,
          key: ValueKey<bool>(obscure),
          size: 20,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}

class _RequirementRow extends StatelessWidget {
  const _RequirementRow({
    required this.label,
    required this.met,
  });

  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final color = met ? AppColors.online : AppColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(
            met ? LucideIcons.circleCheck : LucideIcons.circle,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: met ? FontWeight.w500 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
