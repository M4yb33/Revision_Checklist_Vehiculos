import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../app/routes/app_routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/utils/contact_validator.dart';
import '../providers/auth_provider.dart';
import '../widgets/emapa_logo_badge.dart';
import '../widgets/logout_confirmation.dart';

/// Standalone route wrapper for the inspector profile screen.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.initialEditing = false});

  final bool initialEditing;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.headerDark,
        foregroundColor: Colors.white,
        title: const Row(
          children: [
            Icon(LucideIcons.user, size: 20, color: Colors.white),
            SizedBox(width: 10),
            Text(
              'Perfil',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('home_header_logout_button'),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: 'Cerrar sesión',
            onPressed: () => confirmAndLogout(context),
            icon: const Icon(LucideIcons.logOut, size: 20),
          ),
        ],
      ),
      body: SafeArea(
        child: ProfileContent(initialEditing: initialEditing),
      ),
    );
  }
}

/// Institutional inspector profile body grounded in `refero-design` craft:
/// - Clean institutional header with circular `EmapaLogo.jpeg`, full name, and
///   functional role ("Revisor · EP-EMAPA Ambato") without decorative card soup.
/// - Clear typographic separation between read-only "Identificación" and
///   editable "Datos de contacto" (`PATCH /api/v1/auth/me`).
/// - Shared validation & normalization via [ContactValidator].
class ProfileContent extends StatefulWidget {
  const ProfileContent({super.key, this.initialEditing = false});

  final bool initialEditing;

  @override
  State<ProfileContent> createState() => _ProfileContentState();
}

class _ProfileContentState extends State<ProfileContent> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();

  late bool _isEditing;
  String? _syncedProfileKey;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    _isEditing = widget.initialEditing;
  }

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

  void _enterEditMode(String email, String? phone) {
    context.read<AuthProvider>().clearError();
    _emailController.text = email;
    _phoneController.text = phone ?? '';
    setState(() {
      _successMessage = null;
      _isEditing = true;
    });
  }

  void _cancelEdit(String email, String? phone) {
    context.read<AuthProvider>().clearError();
    FocusScope.of(context).unfocus();
    _emailController.text = email;
    _phoneController.text = phone ?? '';
    setState(() {
      _isEditing = false;
    });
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

    final normalizedEmail =
        ContactValidator.normalizeEmail(_emailController.text);
    final normalizedPhone =
        ContactValidator.normalizePhone(_phoneController.text);

    final updated = await authProvider.updateProfile(
      email: normalizedEmail,
      phone: normalizedPhone,
    );

    if (!mounted) {
      return;
    }

    if (updated) {
      setState(() {
        _isEditing = false;
        _successMessage = 'Datos de contacto actualizados correctamente.';
      });
    } else if (authProvider.status == AuthStatus.unauthenticated) {
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.login,
        (_) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final profile = authProvider.profile;
    final isBusy = authProvider.isBusy;
    final errorMessage = authProvider.errorMessage;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    if (profile == null) {
      return const Center(
        child: Text(
          'No hay información de perfil disponible.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
        ),
      );
    }

    _syncControllers(profile.email, profile.phone);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Institutional Identity Header (open, clean, real circular EmapaLogo.jpeg)
              Row(
                key: const Key('profile_identity_header'),
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const EmapaLogoBadge.circular(
                    key: Key('profile_emapa_logo'),
                    size: 54,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.fullName,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.25,
                            height: 1.22,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Revisor · EP-EMAPA Ambato',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const Divider(),
              const SizedBox(height: 18),

              // 2. Identification section (read-only, open typography, no decorative card)
              const Text(
                'IDENTIFICACIÓN',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.9,
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                key: const Key('profile_identification_block'),
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: _ProfileFieldRow(
                  icon: LucideIcons.idCard,
                  label: 'Cédula',
                  value: profile.identification,
                  tabularNumbers: true,
                  emphasized: true,
                ),
              ),
              const SizedBox(height: 18),
              const Divider(),
              const SizedBox(height: 18),

              // 3. Contact section (clean rows in read mode; purposeful form surface in edit mode)
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'DATOS DE CONTACTO',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.9,
                      ),
                    ),
                  ),
                  if (!_isEditing)
                    TextButton.icon(
                      key: const Key('profile_edit_button'),
                      onPressed: isBusy
                          ? null
                          : () => _enterEditMode(profile.email, profile.phone),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.secondaryBlue,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                      icon: const Icon(LucideIcons.pencil, size: 16),
                      label: const Text(
                        'Editar',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              if (_successMessage != null) ...[
                const SizedBox(height: 10),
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
                          LucideIcons.circleCheck,
                          color: AppColors.online,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _successMessage!,
                            style: const TextStyle(
                              color: AppColors.online,
                              fontSize: 13.5,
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
                const SizedBox(height: 10),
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
                          LucideIcons.circleAlert,
                          color: AppColors.danger,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            errorMessage,
                            style: const TextStyle(
                              color: AppColors.danger,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              AnimatedSwitcher(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                switchInCurve: Curves.easeOutCubic,
                child: _isEditing
                    ? Container(
                        key: const ValueKey<String>('profile_edit_mode'),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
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
                                maxLength: ContactValidator.maxEmailLength,
                                autofillHints: const [AutofillHints.email],
                                decoration: const InputDecoration(
                                  hintText: 'Ingresa tu correo electrónico',
                                  counterText: '',
                                  prefixIcon: Icon(
                                    LucideIcons.mail,
                                    size: 20,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                validator: ContactValidator.validateEmail,
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Teléfono',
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
                                autofillHints: const [
                                  AutofillHints.telephoneNumber,
                                ],
                                decoration: const InputDecoration(
                                  hintText: 'Ingresa tu teléfono',
                                  prefixIcon: Icon(
                                    LucideIcons.phone,
                                    size: 20,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                validator:
                                    ContactValidator.validateOptionalPhone,
                                onFieldSubmitted: (_) => _saveContact(),
                              ),
                              const SizedBox(height: 20),
                              Row(
                                children: [
                                  Expanded(
                                    flex: 4,
                                    child: OutlinedButton(
                                      key: const Key(
                                        'profile_cancel_edit_button',
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                      ),
                                      onPressed: isBusy
                                          ? null
                                          : () => _cancelEdit(
                                                profile.email,
                                                profile.phone,
                                              ),
                                      child: const Text(
                                        'Cancelar',
                                        maxLines: 1,
                                        softWrap: false,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    flex: 6,
                                    child: FilledButton(
                                      key: const Key('profile_save_button'),
                                      style: FilledButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                      ),
                                      onPressed: isBusy ? null : _saveContact,
                                      child: isBusy
                                          ? const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                SizedBox(
                                                  width: 18,
                                                  height: 18,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2.2,
                                                    valueColor:
                                                        AlwaysStoppedAnimation<
                                                            Color>(
                                                      Colors.white,
                                                    ),
                                                  ),
                                                ),
                                                SizedBox(width: 10),
                                                Text('Guardando…'),
                                              ],
                                            )
                                          : const Text(
                                              'Guardar cambios',
                                              maxLines: 1,
                                              softWrap: false,
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      )
                    : Column(
                        key: const ValueKey<String>('profile_view_mode'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: _ProfileFieldRow(
                              icon: LucideIcons.mail,
                              label: 'Correo electrónico',
                              value: profile.email,
                            ),
                          ),
                          const Divider(indent: 34),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: _ProfileFieldRow(
                              icon: LucideIcons.phone,
                              label: 'Teléfono',
                              value: (profile.phone != null &&
                                      profile.phone!.trim().isNotEmpty)
                                  ? profile.phone!.trim()
                                  : 'No registrado',
                              tabularNumbers: true,
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileFieldRow extends StatelessWidget {
  const _ProfileFieldRow({
    required this.icon,
    required this.label,
    required this.value,
    this.tabularNumbers = false,
    this.emphasized = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool tabularNumbers;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 20, color: AppColors.primaryDeep),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: emphasized ? 16 : 15.5,
                  fontWeight: emphasized ? FontWeight.w600 : FontWeight.w500,
                  fontFeatures: tabularNumbers
                      ? const [FontFeature.tabularFigures()]
                      : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
