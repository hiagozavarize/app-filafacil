import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/evolution_api_service.dart';
import '../../../../core/services/whatsapp_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/input_formatters.dart';
import '../../../../core/widgets/filafacil_button.dart';
import '../../../../core/widgets/filafacil_header.dart';
import '../../../../core/widgets/filafacil_text_field.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/evolution_bot_provider.dart';

/// Tela de configuração, pareamento via QR Code e teste do Bot WhatsApp (Evolution API).
class WhatsAppBotScreen extends ConsumerStatefulWidget {
  const WhatsAppBotScreen({super.key});

  @override
  ConsumerState<WhatsAppBotScreen> createState() => _WhatsAppBotScreenState();
}

class _WhatsAppBotScreenState extends ConsumerState<WhatsAppBotScreen> {
  late final TextEditingController _urlController;
  late final TextEditingController _apiKeyController;
  late final TextEditingController _instanceController;
  final TextEditingController _testPhoneController = TextEditingController();

  bool _obscureApiKey = true;

  @override
  void initState() {
    super.initState();
    final initial = ref.read(evolutionBotProvider).config;
    _urlController = TextEditingController(text: initial.baseUrl);
    _apiKeyController = TextEditingController(text: initial.apiKey);
    _instanceController = TextEditingController(text: initial.instanceName);

    Future<void>.microtask(_loadAndSyncFields);
  }

  Future<void> _loadAndSyncFields() async {
    await ref.read(evolutionBotProvider.notifier).initializeAndCheckStatus();
    if (!mounted) return;
    final loaded = ref.read(evolutionBotProvider).config;
    setState(() {
      _urlController.text = loaded.baseUrl;
      _apiKeyController.text = loaded.apiKey;
      _instanceController.text = loaded.instanceName;
    });
  }

  @override
  void dispose() {
    _urlController.dispose();
    _apiKeyController.dispose();
    _instanceController.dispose();
    _testPhoneController.dispose();
    super.dispose();
  }

  Future<void> _handleSaveConfig() async {
    FocusScope.of(context).unfocus();
    final url = _urlController.text.trim();
    final apiKey = _apiKeyController.text.trim();
    final instance = _instanceController.text.trim();

    if (url.isEmpty || apiKey.isEmpty || instance.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Preencha URL, API Key e Nome da Instância da Evolution API.',
          ),
          backgroundColor: AppColors.vermelho,
        ),
      );
      return;
    }

    final status = await ref
        .read(evolutionBotProvider.notifier)
        .saveConfig(baseUrl: url, apiKey: apiKey, instanceName: instance);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Configuração salva! Status: ${status.displayLabel}'),
        backgroundColor: status.isConnected
            ? AppColors.verdeSucesso
            : AppColors.azulUbs,
      ),
    );
  }

  Future<void> _handleGenerateQr() async {
    FocusScope.of(context).unfocus();
    // Salva os valores digitados antes de criar/conectar a instância
    if (_urlController.text.trim().isNotEmpty &&
        _apiKeyController.text.trim().isNotEmpty &&
        _instanceController.text.trim().isNotEmpty) {
      await ref.read(evolutionBotProvider.notifier).saveConfig(
        baseUrl: _urlController.text,
        apiKey: _apiKeyController.text,
        instanceName: _instanceController.text,
      );
    }

    final result = await ref
        .read(evolutionBotProvider.notifier)
        .generateQrCode();
    if (!mounted) return;
    if (result.status == EvolutionConnectionStatus.unreachable) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.message ?? 'Não foi possível conectar à Evolution API.',
          ),
          backgroundColor: AppColors.vermelho,
        ),
      );
    } else if (result.status.isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('WhatsApp conectado com sucesso!'),
          backgroundColor: AppColors.verdeSucesso,
        ),
      );
    }
  }

  Future<void> _handleDisconnect() async {
    final ok = await ref.read(evolutionBotProvider.notifier).disconnectBot();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'WhatsApp desconectado da instância.'
              : 'Não foi possível desconectar a instância.',
        ),
        backgroundColor: ok ? AppColors.azulUbs : AppColors.vermelho,
      ),
    );
  }

  Future<void> _handleSendTest() async {
    FocusScope.of(context).unfocus();
    final normalized = WhatsAppMessageHelper.normalizeBrazilPhone(
      _testPhoneController.text,
    );
    if (normalized == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Informe um número válido com DDD para enviar o teste.',
          ),
          backgroundColor: AppColors.vermelho,
        ),
      );
      return;
    }

    final ubsName = ref.read(authProvider).agent.assignedUbs;
    final testMessage =
        '*FilaFácil UBS* — Teste de Bot\n\n'
        'O bot de confirmação via Evolution API da unidade *$ubsName* está ativo e pronto para enviar senhas aos pacientes!';

    final result = await ref
        .read(evolutionBotProvider.notifier)
        .sendConfirmation(normalizedPhone: normalized, message: testMessage);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? 'Mensagem de teste enviada com sucesso pelo Bot!'
              : (result.errorMessage ?? 'Falha ao enviar mensagem de teste.'),
        ),
        backgroundColor: result.success
            ? AppColors.verdeSucesso
            : AppColors.vermelho,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final agent = ref.watch(authProvider).agent;
    final botState = ref.watch(evolutionBotProvider);
    final (badgeBg, badgeFg) = switch (botState.status) {
      EvolutionConnectionStatus.connected => (
        AppColors.verdeClaro,
        AppColors.verdeSucesso,
      ),
      EvolutionConnectionStatus.connecting => (
        AppColors.amarelo.withValues(alpha: 0.2),
        AppColors.azulProfundo,
      ),
      EvolutionConnectionStatus.unreachable ||
      EvolutionConnectionStatus.disconnected => (
        AppColors.vermelho.withValues(alpha: 0.12),
        AppColors.vermelho,
      ),
      EvolutionConnectionStatus.unknown => (
        AppColors.cinzaClaro,
        AppColors.cinzaEscuro,
      ),
    };

    return Scaffold(
      appBar: FilaFacilHeader(
        agentName: agent.name,
        agentRole: agent.roleDisplayLabel,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(23, 20, 24, 36),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Bot WhatsApp (Evolution API)',
                  style: AppTextStyles.pageTitle,
                ),
                const SizedBox(height: 18),
                // Card 1: Status e Conexão via QR Code
                SectionCard(
                  title: 'Status da Instância',
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            botState.status.isConnected
                                ? Icons.check_circle_rounded
                                : Icons.sensors_rounded,
                            size: 16,
                            color: badgeFg,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              botState.status.displayLabel,
                              style: AppTextStyles.caption.copyWith(
                                color: badgeFg,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      'Instância: ${botState.config.instanceName}\nServidor: ${botState.config.cleanBaseUrl}',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.caption,
                    ),
                    if (botState.statusMessage != null &&
                        botState.errorMessage == null)
                      Text(
                        botState.statusMessage!,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.azulUbs,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (botState.errorMessage != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.vermelho.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.vermelho.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          botState.errorMessage!,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.vermelho,
                          ),
                        ),
                      ),
                    if (botState.qrCodeBytes != null &&
                        !botState.status.isConnected) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.branco,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.azulClaro),
                        ),
                        child: Column(
                          children: [
                            Image.memory(
                              botState.qrCodeBytes!,
                              key: const Key('evolution_qr_image'),
                              width: 210,
                              height: 210,
                              fit: BoxFit.contain,
                            ),
                            if (botState.pairingCode != null &&
                                botState.pairingCode!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Código: ${botState.pairingCode}',
                                style: AppTextStyles.bodyMedium.copyWith(
                                  color: AppColors.azulUbs,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Text(
                        'No WhatsApp da UBS, abra Aparelhos conectados > Conectar aparelho e aponte para o QR Code acima.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.caption.copyWith(fontSize: 11.5),
                      ),
                    ],
                    if (!botState.status.isConnected)
                      FilaFacilButton(
                        key: const Key('generate_qr_button'),
                        label: botState.qrCodeBytes != null
                            ? 'Atualizar QR Code'
                            : 'Gerar QR Code para Conectar',
                        variant: FilaFacilButtonVariant.success,
                        width: 280,
                        isLoading: botState.isLoading,
                        onPressed: _handleGenerateQr,
                      ),
                    FilaFacilButton(
                      key: const Key('check_bot_status_button'),
                      label: 'Verificar Conexão',
                      width: 280,
                      isLoading: botState.isLoading,
                      onPressed: () => ref
                          .read(evolutionBotProvider.notifier)
                          .initializeAndCheckStatus(),
                    ),
                    if (botState.status.isConnected)
                      FilaFacilButton(
                        label: 'Desconectar WhatsApp',
                        variant: FilaFacilButtonVariant.dangerOutline,
                        width: 280,
                        onPressed: _handleDisconnect,
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                // Card 2: Configuração da Evolution API
                SectionCard(
                  title: 'Servidor Evolution API',
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _UrlPresetChip(
                          label: 'Nuvem Render (Padrão)',
                          onTap: () => setState(
                            () => _urlController.text =
                                'https://filafacil-evolution-api.onrender.com',
                          ),
                        ),
                        _UrlPresetChip(
                          label: 'Local (10.0.2.2)',
                          onTap: () => setState(
                            () => _urlController.text = 'http://10.0.2.2:8080',
                          ),
                        ),
                      ],
                    ),
                    FormQuestionField(
                      key: const Key('evolution_url_field'),
                      label: 'URL da Evolution API (Nuvem)',
                      hintText: 'ex: https://filafacil-evolution-api.onrender.com',
                      controller: _urlController,
                      keyboardType: TextInputType.url,
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('API Key', style: AppTextStyles.formLabel),
                        const SizedBox(height: 6),
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.branco,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.cinzaEscuro.withValues(
                                alpha: 0.35,
                              ),
                              width: 0.6,
                            ),
                          ),
                          child: TextField(
                            key: const Key('evolution_apikey_field'),
                            controller: _apiKeyController,
                            obscureText: _obscureApiKey,
                            style: AppTextStyles.bodyMedium,
                            decoration: InputDecoration(
                              hintText: 'filafacil-ubs-evolution-key-2026',
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureApiKey
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 18,
                                  color: AppColors.cinzaEscuro,
                                ),
                                onPressed: () => setState(
                                  () => _obscureApiKey = !_obscureApiKey,
                                ),
                              ),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                    FormQuestionField(
                      key: const Key('evolution_instance_field'),
                      label: 'Nome da Instância',
                      hintText: 'ex: filafacil-ubs',
                      controller: _instanceController,
                    ),
                    Center(
                      child: FilaFacilButton(
                        key: const Key('save_evolution_config_button'),
                        label: 'Salvar Configuração',
                        width: 280,
                        isLoading: botState.isLoading,
                        onPressed: _handleSaveConfig,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                // Card 3: Teste Rápido do Bot
                SectionCard(
                  title: 'Testar Envio do Bot',
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FormQuestionField(
                      key: const Key('bot_test_phone_field'),
                      label: 'Telefone WhatsApp para Teste',
                      hintText: 'ex: (99) 98888-7777',
                      controller: _testPhoneController,
                      keyboardType: TextInputType.phone,
                      inputFormatters: const [PhoneBrInputFormatter()],
                    ),
                    Center(
                      child: FilaFacilButton(
                        key: const Key('send_test_bot_button'),
                        label: 'Enviar Mensagem de Teste',
                        variant: FilaFacilButtonVariant.success,
                        width: 280,
                        isLoading: botState.isSending,
                        onPressed: _handleSendTest,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UrlPresetChip extends StatelessWidget {
  const _UrlPresetChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(99),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.branco,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: AppColors.azulClaro),
        ),
        child: Text(
          label,
          style: AppTextStyles.caption.copyWith(
            color: AppColors.azulUbs,
            fontWeight: FontWeight.w600,
            fontSize: 11,
          ),
        ),
      ),
    );
  }
}
