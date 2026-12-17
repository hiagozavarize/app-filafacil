import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/env_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/filafacil_button.dart';
import '../../../../core/widgets/filafacil_logo.dart';
import '../../../../core/widgets/filafacil_text_field.dart';
import '../providers/auth_provider.dart';

/// 02. `Login` (Node `9:204` / `31:102` no Figma).
/// Integrada a `POST /api/auth/login` e `POST /api/auth/forgot-password`.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  late final TextEditingController _loginController;
  late final TextEditingController _passwordController;
  bool _obscurePassword = true;
  bool _rememberMe = true;

  @override
  void initState() {
    super.initState();
    final prefillMock = kDebugMode && EnvConfig.useMockBackend;
    _loginController = TextEditingController(
      text: prefillMock ? 'demo@saude.ubs.gov.br' : '',
    );
    _passwordController = TextEditingController();
  }

  @override
  void dispose() {
    _loginController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();
    final success = await ref
        .read(authProvider.notifier)
        .login(
          login: _loginController.text,
          password: _passwordController.text,
          rememberMe: _rememberMe,
        );
    if (!mounted) return;
    if (success) {
      context.go('/home');
    } else {
      final error = ref.read(authProvider).errorMessage;
      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error),
            backgroundColor: AppColors.vermelho,
          ),
        );
      }
    }
  }

  Future<void> _showForgotPasswordDialog() async {
    final emailOrCpf = await showDialog<String>(
      context: context,
      builder: (_) => _ForgotPasswordDialog(
        initialValue: _loginController.text.trim(),
      ),
    );

    if (emailOrCpf == null || emailOrCpf.isEmpty || !mounted) return;

    final ok = await ref
        .read(authProvider.notifier)
        .forgotPassword(emailOrCpf: emailOrCpf);

    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Instruções de recuperação enviadas, caso o cadastro exista.',
          ),
          backgroundColor: AppColors.verdeSaude,
        ),
      );
    } else {
      final error = ref.read(authProvider).errorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error ?? 'Não foi possível solicitar a recuperação.'),
          backgroundColor: AppColors.vermelho,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    return Scaffold(
      backgroundColor: AppColors.azulUbs,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const FilaFacilLogo(fontSize: 36, badgeFontSize: 14),
                const SizedBox(height: 52),
                AuthPlaceholderField(
                  label: 'CPF ou E-mail:',
                  hintText: '000.000.000-00 ou email@ubs.gov.br',
                  controller: _loginController,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 18),
                AuthPlaceholderField(
                  label: 'Senha:',
                  hintText: '••••••••••••',
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  suffixIcon: IconButton(
                    key: const Key('toggle_password_visibility'),
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    tooltip: _obscurePassword
                        ? 'Mostrar senha'
                        : 'Ocultar senha',
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                      color: AppColors.azulUbs,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: 240,
                  child: InkWell(
                    key: const Key('remember_me_toggle'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: authState.isLoading
                        ? null
                        : () => setState(() => _rememberMe = !_rememberMe),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: Checkbox(
                              value: _rememberMe,
                              onChanged: authState.isLoading
                                  ? null
                                  : (value) => setState(
                                        () => _rememberMe = value ?? false,
                                      ),
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              fillColor: WidgetStateProperty.resolveWith(
                                (states) =>
                                    states.contains(WidgetState.selected)
                                    ? AppColors.verdeSaude
                                    : AppColors.cinzaClaro,
                              ),
                              checkColor: AppColors.branco,
                              side: const BorderSide(
                                color: AppColors.cinzaClaro,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Manter-se conectado',
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.branco,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: authState.isLoading
                      ? null
                      : _showForgotPasswordDialog,
                  child: Text(
                    'Esqueci minha senha',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.cinzaClaro,
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.cinzaClaro,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    Text(
                      'Ainda não possui registro?',
                      style: AppTextStyles.bodyRegular.copyWith(
                        color: AppColors.branco,
                      ),
                    ),
                    InkWell(
                      onTap: () => context.push('/register'),
                      child: Text(
                        'Clique aqui',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.branco,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                          decorationColor: AppColors.branco,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                FilaFacilButton(
                  label: 'Fazer Login',
                  variant: FilaFacilButtonVariant.lightBlue,
                  width: 180,
                  height: 44,
                  isLoading: authState.isLoading,
                  onPressed: _handleLogin,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ForgotPasswordDialog extends StatefulWidget {
  const _ForgotPasswordDialog({required this.initialValue});

  final String initialValue;

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  late final TextEditingController _recoveryController;

  @override
  void initState() {
    super.initState();
    _recoveryController = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _recoveryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text('Recuperar Senha', style: AppTextStyles.sectionTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Informe seu CPF ou e-mail institucional cadastrado na UBS:',
            style: AppTextStyles.bodyRegular,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _recoveryController,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              hintText: 'CPF ou e-mail',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: () =>
              Navigator.of(context).pop(_recoveryController.text.trim()),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.azulUbs,
            foregroundColor: AppColors.branco,
          ),
          child: const Text('Enviar'),
        ),
      ],
    );
  }
}
