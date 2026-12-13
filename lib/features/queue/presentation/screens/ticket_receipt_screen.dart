import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/services/whatsapp_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/input_formatters.dart';
import '../../../../core/widgets/filafacil_button.dart';
import '../../../../core/widgets/filafacil_header.dart';
import '../../../../core/widgets/filafacil_text_field.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../whatsapp_bot/presentation/providers/evolution_bot_provider.dart';
import '../../domain/entities/queue_ticket.dart';
import '../providers/queue_provider.dart';

/// 07. `menu inicial - comprovante de agendamento` (Node `11:433` no Figma).
/// Integrada ao Bot de confirmação via Evolution API (`POST /message/sendText/{instance}`).
class TicketReceiptScreen extends ConsumerStatefulWidget {
  const TicketReceiptScreen({super.key});

  @override
  ConsumerState<TicketReceiptScreen> createState() =>
      _TicketReceiptScreenState();
}

class _TicketReceiptScreenState extends ConsumerState<TicketReceiptScreen> {
  final _phoneController = TextEditingController();
  final _messageController = TextEditingController();

  String? _initializedTicketId;
  bool _sentByBot = false;
  bool _showManualFallback = false;

  @override
  void initState() {
    super.initState();
    final initialTicket = _resolveTicket(ref.read(queueProvider));
    if (initialTicket != null) {
      _applyTicketDefaults(initialTicket);
    }
    Future<void>.microtask(() {
      if (mounted) {
        ref.read(evolutionBotProvider.notifier).initializeAndCheckStatus();
      }
    });
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  QueueTicket? _resolveTicket(QueueState queueState) {
    return queueState.latestCreatedTicket ??
        (queueState.tickets.isNotEmpty ? queueState.tickets.last : null);
  }

  void _applyTicketDefaults(QueueTicket ticket) {
    _initializedTicketId = ticket.id;
    _sentByBot = false;
    _showManualFallback = false;
    _phoneController.text = formatPhoneBr(ticket.phone);
    _messageController.text = WhatsAppMessageHelper.buildConfirmationMessage(
      ticket,
    );
  }

  String? _validateAndNormalizePhone() {
    final rawPhone = _phoneController.text.trim();
    if (rawPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Digite o contato WhatsApp do paciente (DDD + número).',
          ),
          backgroundColor: AppColors.vermelho,
        ),
      );
      return null;
    }

    final normalizedPhone = WhatsAppMessageHelper.normalizeBrazilPhone(
      rawPhone,
    );
    if (normalizedPhone == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Número inválido. Informe o DDD + número com 10 ou 11 dígitos.',
          ),
          backgroundColor: AppColors.vermelho,
        ),
      );
      return null;
    }
    return normalizedPhone;
  }

  Future<void> _sendViaEvolutionBot(QueueTicket ticket) async {
    FocusScope.of(context).unfocus();
    final normalizedPhone = _validateAndNormalizePhone();
    if (normalizedPhone == null) return;

    final messageText = _messageController.text.trim().isNotEmpty
        ? _messageController.text.trim()
        : WhatsAppMessageHelper.buildConfirmationMessage(ticket);

    final result = await ref
        .read(evolutionBotProvider.notifier)
        .sendConfirmation(
          normalizedPhone: normalizedPhone,
          message: messageText,
        );

    if (!mounted) return;

    if (result.success) {
      setState(() {
        _sentByBot = true;
        _showManualFallback = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Mensagem enviada pelo Bot WhatsApp para ${formatPhoneBr(normalizedPhone)}!',
          ),
          backgroundColor: AppColors.verdeSucesso,
        ),
      );
    } else {
      setState(() {
        _sentByBot = false;
        _showManualFallback = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.errorMessage ??
                'Não foi possível enviar pelo Bot da Evolution API.',
          ),
          backgroundColor: AppColors.vermelho,
          action: SnackBarAction(
            label: 'Configurar Bot',
            textColor: AppColors.branco,
            onPressed: () => context.push('/whatsapp-bot'),
          ),
        ),
      );
    }
  }

  Future<void> _openManualWhatsAppFallback(QueueTicket ticket) async {
    FocusScope.of(context).unfocus();
    final normalizedPhone = _validateAndNormalizePhone();
    if (normalizedPhone == null) return;

    final messageText = _messageController.text.trim().isNotEmpty
        ? _messageController.text.trim()
        : WhatsAppMessageHelper.buildConfirmationMessage(ticket);

    await ref
        .read(whatsAppServiceProvider)
        .sendMessage(normalizedPhone: normalizedPhone, message: messageText);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<QueueState>(queueProvider, (previous, next) {
      final nextTicket = _resolveTicket(next);
      if (nextTicket != null && nextTicket.id != _initializedTicketId) {
        setState(() {
          _applyTicketDefaults(nextTicket);
        });
      }
    });

    final agent = ref.watch(authProvider).agent;
    final queueState = ref.watch(queueProvider);
    final botState = ref.watch(evolutionBotProvider);
    final ticket = _resolveTicket(queueState);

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
            child: ticket == null
                ? SectionCard(
                    title: 'Nenhuma Senha Selecionada',
                    children: [
                      const Text(
                        'Emita uma nova senha para visualizar o comprovante.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodyRegular,
                      ),
                      FilaFacilButton(
                        label: 'Voltar ao Menu Inicial',
                        width: 260,
                        onPressed: () => context.go('/home'),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Senha Gerada', style: AppTextStyles.pageTitle),
                      const SizedBox(height: 18),
                      SectionCard(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.verdeClaro,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '✓ Senha Registrada na Fila SUS',
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.verdeSucesso,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 18,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.azulUbs,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  'SENHA DE ATENDIMENTO',
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.cinzaClaro,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  ticket.ticketCode,
                                  style: const TextStyle(
                                    fontFamily: AppTextStyles.fontFamily,
                                    fontSize: 38,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.branco,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${ticket.priority.shortLabel} • ${ticket.scheduledTime}',
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.verdeClaro,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _TicketInfoRow(
                            label: 'Paciente',
                            value: ticket.patientName,
                          ),
                          if (ticket.cpf.isNotEmpty)
                            _TicketInfoRow(label: 'CPF', value: ticket.cpf),
                          if (ticket.phone.isNotEmpty)
                            _TicketInfoRow(
                              label: 'Contato',
                              value: ticket.phone,
                            ),
                          if (ticket.susCard.isNotEmpty)
                            _TicketInfoRow(
                              label: 'Cartão SUS',
                              value: ticket.susCard,
                            ),
                          _TicketInfoRow(
                            label: 'Prioridade',
                            value: ticket.priorityLabel,
                          ),
                          _TicketInfoRow(
                            label: 'Especialidade',
                            value: '${ticket.specialty} • ${ticket.room}',
                          ),
                          _TicketInfoRow(
                            label: 'Unidade',
                            value: ticket.ubsName,
                          ),
                          _TicketInfoRow(
                            label: 'Data e Horário',
                            value:
                                '${ticket.scheduledDate} às ${ticket.scheduledTime}',
                          ),
                          _TicketInfoRow(
                            label: 'Protocolo',
                            value: ticket.protocol,
                          ),
                          const Divider(height: 16),
                          Row(
                            children: [
                              const Icon(
                                Icons.smart_toy_outlined,
                                size: 18,
                                color: AppColors.verdeSucesso,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Bot WhatsApp (Evolution API)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: AppColors.azulUbs,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              InkWell(
                                key: const Key('receipt_configure_bot_chip'),
                                borderRadius: BorderRadius.circular(99),
                                onTap: () => context.push('/whatsapp-bot'),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: botState.status.isConnected
                                        ? AppColors.verdeClaro
                                        : AppColors.branco,
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(
                                      color: botState.status.isConnected
                                          ? AppColors.verdeSucesso
                                          : AppColors.azulClaro,
                                    ),
                                  ),
                                  child: Text(
                                    botState.status.isConnected
                                        ? '● Bot Online'
                                        : '⚙ Configurar',
                                    style: AppTextStyles.caption.copyWith(
                                      color: botState.status.isConnected
                                          ? AppColors.verdeSucesso
                                          : AppColors.azulUbs,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          FormQuestionField(
                            key: const Key('receipt_whatsapp_phone_field'),
                            label: 'Contato do Paciente (WhatsApp)',
                            hintText: 'ex: (99) 98888-7777',
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            inputFormatters: const [PhoneBrInputFormatter()],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Flexible(
                                    child: Text(
                                      'Mensagem Padrão de Confirmação',
                                      style: AppTextStyles.formLabel,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  InkWell(
                                    onTap: () {
                                      setState(() {
                                        _messageController.text =
                                            WhatsAppMessageHelper.buildConfirmationMessage(
                                              ticket,
                                            );
                                      });
                                    },
                                    child: Text(
                                      'Restaurar padrão',
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.azulUbs,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Container(
                                decoration: BoxDecoration(
                                  color: AppColors.verdeClaro.withValues(
                                    alpha: 0.35,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppColors.verdeSucesso.withValues(
                                      alpha: 0.45,
                                    ),
                                    width: 0.8,
                                  ),
                                ),
                                child: TextField(
                                  key: const Key(
                                    'receipt_whatsapp_message_field',
                                  ),
                                  controller: _messageController,
                                  minLines: 5,
                                  maxLines: 8,
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.cinzaEscuro,
                                    fontSize: 12.5,
                                    height: 1.4,
                                  ),
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    contentPadding: EdgeInsets.all(12),
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_sentByBot)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.verdeClaro,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    size: 18,
                                    color: AppColors.verdeSucesso,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Confirmação enviada automaticamente pelo Bot WhatsApp!',
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.verdeSucesso,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 4),
                          Center(
                            child: FilaFacilButton(
                              key: const Key('send_whatsapp_button'),
                              label: 'Enviar Senha pelo WhatsApp',
                              variant: FilaFacilButtonVariant.success,
                              width: 290,
                              isLoading: botState.isSending,
                              onPressed: () => _sendViaEvolutionBot(ticket),
                            ),
                          ),
                          if (_showManualFallback)
                            Center(
                              child: TextButton.icon(
                                key: const Key('manual_whatsapp_fallback_btn'),
                                onPressed: () =>
                                    _openManualWhatsAppFallback(ticket),
                                icon: const Icon(
                                  Icons.open_in_new_rounded,
                                  size: 16,
                                  color: AppColors.verdeSucesso,
                                ),
                                label: Text(
                                  'Bot desconectado? Abrir conversa manualmente',
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.verdeSucesso,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          Center(
                            child: FilaFacilButton(
                              label: 'Voltar ao Menu Inicial',
                              width: 290,
                              onPressed: () => context.go('/home'),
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

class _TicketInfoRow extends StatelessWidget {
  const _TicketInfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTextStyles.bodyRegular),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.azulUbs,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
