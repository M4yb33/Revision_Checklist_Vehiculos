import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app/routes/app_routes.dart';
import '../../app/theme/app_theme.dart';
import '../../core/utils/ecuadorian_id_validator.dart';
import '../providers/auth_provider.dart';
import '../widgets/emapa_logo_badge.dart';

/// Inspector login screen that receives the square `Emapa.png` emblem via [Hero]
/// from [SplashScreen] and fades/slides the login form smoothly beneath it.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _identificationController = TextEditingController();
  final _passwordController = TextEditingController();
  final _identificationFocus = FocusNode();
  final _passwordFocus = FocusNode();

  late final AnimationController _entranceController;
  late final Animation<double> _headerTextOpacity;
  late final Animation<double> _formOpacity;
  late final Animation<Offset> _formSlide;

  bool _entranceStarted = false;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
    _headerTextOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.08, 0.65, curve: Curves.easeOut),
    );
    _formOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.20, 1.0, curve: Curves.easeOut),
    );
    _formSlide = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.20, 1.0, curve: Curves.easeOutCubic),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entranceStarted) {
      return;
    }
    _entranceStarted = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _entranceController.value = 1.0;
    } else {
      _entranceController.forward();
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _identificationController.dispose();
    _passwordController.dispose();
    _identificationFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.isBusy) {
      return;
    }

    authProvider.clearError();
    if (!(_formKey.currentState?.validate() ?? false)) {
      if (EcuadorianIdValidator.validateField(_identificationController.text) !=
          null) {
        _identificationFocus.requestFocus();
      } else {
        _passwordFocus.requestFocus();
      }
      return;
    }

    FocusScope.of(context).unfocus();

    final success = await authProvider.login(
      identification: _identificationController.text.trim(),
      password: _passwordController.text,
    );

    if (!mounted || !success) {
      return;
    }

    final destination = authProvider.requiresPasswordChange
        ? AppRoutes.changePassword
        : AppRoutes.home;
    Navigator.of(context).pushReplacementNamed(destination);
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final isBusy = authProvider.isBusy;
    final errorMessage = authProvider.errorMessage;

    return Scaffold(
      backgroundColor: AppColors.headerDark,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compactHeader = constraints.maxHeight < 640;
            final horizontalPadding = constraints.maxWidth >= 600 ? 32.0 : 24.0;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding,
                        compactHeader ? 16 : 28,
                        horizontalPadding,
                        compactHeader ? 16 : 28,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Hero(
                            tag: EmapaLogoBadge.heroTag,
                            child: Material(
                              type: MaterialType.transparency,
                              child: EmapaLogoBadge(
                                key: const Key('login_hero_emblem'),
                                height: compactHeader ? 46 : 64,
                              ),
                            ),
                          ),
                          SizedBox(height: compactHeader ? 10 : 16),
                          FadeTransition(
                            opacity: _headerTextOpacity,
                            child: Column(
                              children: [
                                Text(
                                  'Revisión de Vehículos',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: compactHeader ? 20 : 23,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -0.2,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'EP-EMAPA Ambato · Control de flota',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xFFCBD5E1),
                                    fontSize: 13,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: FadeTransition(
                    opacity: _formOpacity,
                    child: SlideTransition(
                      position: _formSlide,
                      child: Container(
                        decoration: const BoxDecoration(
                          color: AppColors.canvas,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(24),
                          ),
                        ),
                        child: SingleChildScrollView(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: EdgeInsets.fromLTRB(
                            horizontalPadding,
                            compactHeader ? 20 : 28,
                            horizontalPadding,
                            28,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 460),
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const Text(
                                      'Bienvenido',
                                      style: TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 22,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    const Text(
                                      'Ingresa tu cédula y tu contraseña asignada para continuar.',
                                      style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 14,
                                        height: 1.45,
                                      ),
                                    ),
                                    if (errorMessage != null) ...[
                                      const SizedBox(height: 18),
                                      Semantics(
                                        liveRegion: true,
                                        child: Container(
                                          padding: const EdgeInsets.all(14),
                                          decoration: BoxDecoration(
                                            color: AppColors.dangerBg,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            border: Border.all(
                                              color: AppColors.dangerBorder,
                                            ),
                                          ),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Icon(
                                                Icons.error_outline,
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
                                    const SizedBox(height: 22),
                                    const Text(
                                      'Cédula',
                                      style: TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    TextFormField(
                                      key: const Key(
                                        'login_identification_field',
                                      ),
                                      controller: _identificationController,
                                      focusNode: _identificationFocus,
                                      enabled: !isBusy,
                                      keyboardType: TextInputType.number,
                                      textInputAction: TextInputAction.next,
                                      autocorrect: false,
                                      enableSuggestions: false,
                                      maxLength: 10,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                      ],
                                      decoration: const InputDecoration(
                                        hintText: 'Ingresa tu cédula',
                                        prefixIcon: Icon(Icons.badge_outlined),
                                        counterText: '',
                                      ),
                                      validator:
                                          EcuadorianIdValidator.validateField,
                                      onFieldSubmitted: (_) =>
                                          _passwordFocus.requestFocus(),
                                    ),
                                    const SizedBox(height: 18),
                                    const Text(
                                      'Contraseña',
                                      style: TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    TextFormField(
                                      key: const Key('login_password_field'),
                                      controller: _passwordController,
                                      focusNode: _passwordFocus,
                                      enabled: !isBusy,
                                      obscureText: _obscurePassword,
                                      textInputAction: TextInputAction.done,
                                      autocorrect: false,
                                      enableSuggestions: false,
                                      autofillHints: const [
                                        AutofillHints.password,
                                      ],
                                      decoration: InputDecoration(
                                        hintText: 'Ingresa tu contraseña',
                                        prefixIcon:
                                            const Icon(Icons.lock_outline),
                                        suffixIcon: IconButton(
                                          key: const Key(
                                            'login_toggle_password_visibility',
                                          ),
                                          constraints: const BoxConstraints(
                                            minWidth: 48,
                                            minHeight: 48,
                                          ),
                                          tooltip: _obscurePassword
                                              ? 'Mostrar contraseña'
                                              : 'Ocultar contraseña',
                                          onPressed: isBusy
                                              ? null
                                              : () => setState(
                                                    () => _obscurePassword =
                                                        !_obscurePassword,
                                                  ),
                                          icon: Icon(
                                            _obscurePassword
                                                ? Icons.visibility_outlined
                                                : Icons.visibility_off_outlined,
                                          ),
                                        ),
                                      ),
                                      validator: (value) {
                                        if (value == null || value.isEmpty) {
                                          return 'Ingresa tu contraseña.';
                                        }
                                        return null;
                                      },
                                      onFieldSubmitted: (_) => _submit(),
                                    ),
                                    const SizedBox(height: 26),
                                    FilledButton(
                                      key: const Key('login_submit_button'),
                                      onPressed: isBusy ? null : _submit,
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
                                                SizedBox(width: 12),
                                                Text('Verificando…'),
                                              ],
                                            )
                                          : const Text('Iniciar sesión'),
                                    ),
                                    const SizedBox(height: 18),
                                    const Text(
                                      '¿Problemas de acceso? Comunícate con el administrador de EMAPA.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 13,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
