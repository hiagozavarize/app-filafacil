import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/privacy_mask.dart';
import '../../../../core/widgets/filafacil_button.dart';
import '../../../../core/widgets/filafacil_header.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/queue_provider.dart';

/// 09. Detalhes do Agendamento na Fila (somente consulta e comprovante;
/// a chamada de pacientes e o painel da TV ficam exclusivamente no sistema web da UBS).
class PatientCallScreen extends ConsumerStatefulWidget {
  const PatientCallScreen({super.key});

  @override
  ConsumerState<PatientCallScreen> createState() => _PatientCallScreenState();
}

class _PatientCallScreenState extends ConsumerState<PatientCallScreen> {
  bool _revealSensitiveData = false;

  @override
  Widget build(BuildContext context) {
    final agent = ref.watch(authProvider).agent;
    final queueState = ref.watch(queueProvider);
    final ticket =
        queueState.selectedCallTicket ??
        (queueState.tickets.isNotEmpty ? queueState.tickets.first : null);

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
                    title: 'Nenhum Paciente Selecionado',
                    children: [
                      const Text(
                        'Selecione um agendamento na fila para visualizar os detalhes.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodyRegular,
                      ),
                      FilaFacilButton(
                        label: 'Voltar para a Fila',
                        onPressed: () => context.pop(),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Detalhes na Fila',
                        style: AppTextStyles.pageTitle,
                      ),
                      const SizedBox(height: 18),
                      SectionCard(
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 16,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.azulProfundo,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  'SENHA AGENDADA NA FILA',
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.azulClaro,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${ticket.positionBadge} • ${ticket.room}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontFamily: AppTextStyles.fontFamily,
                                    fontSize: 28,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.branco,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Status: ${ticket.status.label} • Horário: ${ticket.scheduledTime}',
                                  style: AppTextStyles.caption.copyWith(
                                    color: AppColors.verdeClaro,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Text(
                                  'Ficha do Agendamento',
                                  style: AppTextStyles.sectionTitle,
                                ),
                              ),
                              if (ticket.cpf.isNotEmpty ||
                                  ticket.susCard.isNotEmpty)
                                TextButton.icon(
                                  key: const Key('toggle_sensitive_data'),
                                  onPressed: () => setState(
                                    () => _revealSensitiveData =
                                        !_revealSensitiveData,
                                  ),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  icon: Icon(
                                    _revealSensitiveData
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    size: 16,
                                    color: AppColors.azulUbs,
                                  ),
                                  label: Text(
                                    _revealSensitiveData
                                        ? 'Ocultar'
                                        : 'Exibir',
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.azulUbs,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          _FichaRow(label: 'Nome:', value: ticket.patientName),
                          if (ticket.cpf.isNotEmpty)
                            _FichaRow(
                              label: ticket.age > 0 ? 'Idade / CPF:' : 'CPF:',
                              value: ticket.age > 0
                                  ? '${ticket.age} anos • ${_revealSensitiveData ? ticket.cpf : PrivacyMask.maskCpf(ticket.cpf)}'
                                  : (_revealSensitiveData
                                        ? ticket.cpf
                                        : PrivacyMask.maskCpf(ticket.cpf)),
                            ),
                          if (ticket.susCard.isNotEmpty)
                            _FichaRow(
                              label: 'Cartão SUS:',
                              value: _revealSensitiveData
                                  ? ticket.susCard
                                  : PrivacyMask.maskSusCard(ticket.susCard),
                            ),
                          _FichaRow(
                            label: 'Prioridade Legal:',
                            value: ticket.priorityLabel,
                          ),
                          _FichaRow(
                            label: 'Especialidade:',
                            value: ticket.specialty,
                          ),
                          _FichaRow(
                            label: 'Unidade / Sala:',
                            value: '${ticket.ubsName} • ${ticket.room}',
                          ),
                          _FichaRow(
                            label: 'Data e Hora:',
                            value:
                                '${ticket.scheduledDate} às ${ticket.scheduledTime}',
                          ),
                          _FichaRow(
                            label: 'Observações:',
                            value: ticket.triageNotes,
                          ),
                          const SizedBox(height: 4),
                          FilaFacilButton(
                            label: 'Ver Comprovante da Senha',
                            variant: FilaFacilButtonVariant.success,
                            width: 290,
                            onPressed: () {
                              ref
                                  .read(queueProvider.notifier)
                                  .selectTicketForCall(ticket);
                              context.push('/ticket-receipt');
                            },
                          ),
                          FilaFacilButton(
                            label: 'Voltar para a Fila',
                            width: 290,
                            onPressed: () {
                              if (context.canPop()) {
                                context.pop();
                              } else {
                                context.go('/consult-queue');
                              }
                            },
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

class _FichaRow extends StatelessWidget {
  const _FichaRow({required this.label, required this.value});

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
