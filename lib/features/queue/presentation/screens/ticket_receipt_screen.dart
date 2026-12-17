import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/services/whatsapp_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/input_formatters.dart';
import '../../../../core/utils/privacy_mask.dart';
import '../../../../core/widgets/filafacil_button.dart';
import '../../../../core/widgets/filafacil_header.dart';
import '../../../../core/widgets/filafacil_text_field.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../domain/entities/queue_ticket.dart';
import '../providers/queue_provider.dart';

/// 07. `menu inicial - comprovante de agendamento` (Node `11:433` no Figma).
/// Redireciona diretamente para o WhatsApp do agente de saúde já com a mensagem
/// pré-pronta contendo todos os dados do agendamento do paciente na fila.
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
  bool _isOpeningWhatsApp = false;

  @override
  void initState() {
    super.initState();
    final initialTicket = _resolveTicket(ref.read(queueProvider));
    if (initialTicket != null) {
      _applyTicketDefaults(initialTicket);
    }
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
    _phoneController.text = formatPhoneBr(ticket.phone);
    _messageController.text = WhatsAppMessageHelper.buildConfirmationMessage(
      ticket,
    );
  }

  Future<void> _openWhatsAppWithPreFilledMessage(QueueTicket ticket) async {
    FocusScope.of(context).unfocus();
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
      return;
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
      return;
    }

    final messageText = _messageController.text.trim().isNotEmpty
        ? _messageController.text.trim()
        : WhatsAppMessageHelper.buildConfirmationMessage(ticket);

    setState(() => _isOpeningWhatsApp = true);
    try {
      final launched = await ref
          .read(whatsAppServiceProvider)
          .sendMessage(normalizedPhone: normalizedPhone, message: messageText);
      if (!mounted) return;
      if (launched) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Redirecionando ao WhatsApp para enviar a senha ${ticket.ticketCode}!',
            ),
            backgroundColor: AppColors.verdeSucesso,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Não foi possível abrir o WhatsApp neste dispositivo.',
            ),
            backgroundColor: AppColors.vermelho,
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Erro ao abrir o WhatsApp. Verifique se o aplicativo está instalado.',
          ),
          backgroundColor: AppColors.vermelho,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isOpeningWhatsApp = false);
      }
    }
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
                            _TicketInfoRow(
                              label: 'CPF',
                              value: PrivacyMask.maskCpf(ticket.cpf),
                            ),
                          if (ticket.phone.isNotEmpty)
                            _TicketInfoRow(
                              label: 'Contato',
                              value: PrivacyMask.maskPhone(ticket.phone),
                            ),
                          if (ticket.susCard.isNotEmpty)
                            _TicketInfoRow(
                              label: 'Cartão SUS',
                              value: PrivacyMask.maskSusCard(ticket.susCard),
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
                                Icons.chat_rounded,
                                size: 18,
                                color: AppColors.verdeSucesso,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Enviar Comprovante pelo WhatsApp',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: AppColors.azulUbs,
                                    fontWeight: FontWeight.w700,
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
                                      'Mensagem Pré-pronta do Agendamento',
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
                          const SizedBox(height: 4),
                          Center(
                            child: FilaFacilButton(
                              key: const Key('send_whatsapp_button'),
                              label: 'Enviar Senha pelo WhatsApp',
                              variant: FilaFacilButtonVariant.success,
                              width: 290,
                              isLoading: _isOpeningWhatsApp,
                              onPressed: () =>
                                  _openWhatsAppWithPreFilledMessage(ticket),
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
