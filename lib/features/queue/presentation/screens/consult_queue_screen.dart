import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/privacy_mask.dart';
import '../../../../core/widgets/filafacil_button.dart';
import '../../../../core/widgets/filafacil_header.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/ubs_select_field.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../domain/entities/queue_ticket.dart';
import '../providers/queue_provider.dart';

/// 08. `menu inicial - consultar fila` (Node `6:193` no Figma).
/// Consulta em tempo real os pacientes agendados na fila (`/api/tickets/waiting` e `/api/tickets`).
class ConsultQueueScreen extends ConsumerStatefulWidget {
  const ConsultQueueScreen({super.key});

  @override
  ConsumerState<ConsultQueueScreen> createState() => _ConsultQueueScreenState();
}

class _ConsultQueueScreenState extends ConsumerState<ConsultQueueScreen> {
  static const List<String> _filterPills = <String>[
    'Todos',
    'Clínica',
    'Pediatria',
    'Odontologia',
  ];

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() {
      ref.read(queueProvider.notifier).loadQueue();
    });
  }

  @override
  Widget build(BuildContext context) {
    final agent = ref.watch(authProvider).agent;
    final queueState = ref.watch(queueProvider);
    final notifier = ref.read(queueProvider.notifier);
    final activeTickets = queueState.activeFilteredTickets;
    final unitCounts = queueState.activeCountByUbs;
    final totalAllActive =
        queueState.waitingCount + queueState.inAttendanceCount;
    final filteredUbsTotal =
        queueState.filteredUbsWaitingCount +
        queueState.filteredUbsInAttendanceCount;

    // Monta chips de acesso rápido: "Todas" + unidades com pacientes ativos (+ UBS selecionada se vazia).
    final sortedActiveUnits = unitCounts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        if (byCount != 0) return byCount;
        return a.key.compareTo(b.key);
      });
    final quickUbsChips = <MapEntry<String, int>>[
      MapEntry<String, int>(kAllUbsOption, totalAllActive),
      ...sortedActiveUnits,
      if (queueState.isFilteringBySpecificUbs &&
          !sortedActiveUnits.any(
            (e) =>
                normalizeUbsName(e.key) ==
                normalizeUbsName(queueState.selectedUbs),
          ))
        MapEntry<String, int>(queueState.selectedUbs, 0),
    ];

    return Scaffold(
      appBar: FilaFacilHeader(
        agentName: agent.name,
        agentRole: agent.roleDisplayLabel,
      ),
      body: RefreshIndicator(
        onRefresh: () => notifier.loadQueue(),
        color: AppColors.azulUbs,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(23, 20, 24, 36),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Consultar Fila', style: AppTextStyles.pageTitle),
                  const SizedBox(height: 18),
                  // Card 1: Unidade e Especialidade
                  SectionCard(
                    title: 'Unidade e Especialidade',
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      UbsSelectField(
                        label: 'Filtrar por Unidade de Saúde (UBS)',
                        selectedUbs: queueState.selectedUbs,
                        includeAllOption: true,
                        allOptionSubtitle: 'Exibir fila de todas as unidades',
                        unitCounts: unitCounts,
                        onChanged: notifier.setSelectedUbs,
                      ),
                      if (quickUbsChips.length > 1)
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: quickUbsChips.map((entry) {
                              final isAll = isAllUbsSelection(entry.key);
                              final isSelected =
                                  normalizeUbsName(queueState.selectedUbs) ==
                                  normalizeUbsName(entry.key);
                              final shortLabel = isAll
                                  ? 'Todas (${entry.value})'
                                  : '${entry.key} (${entry.value})';
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: InkWell(
                                  key: Key(
                                    'ubs_chip_${normalizeUbsName(entry.key)}',
                                  ),
                                  borderRadius: BorderRadius.circular(99),
                                  onTap: () =>
                                      notifier.setSelectedUbs(entry.key),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AppColors.verdeSaude
                                          : AppColors.branco,
                                      borderRadius: BorderRadius.circular(99),
                                      border: Border.all(
                                        color: isSelected
                                            ? AppColors.verdeSaude
                                            : AppColors.azulClaro,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          isAll
                                              ? Icons.domain_rounded
                                              : Icons.local_hospital_rounded,
                                          size: 13,
                                          color: isSelected
                                              ? AppColors.branco
                                              : AppColors.azulUbs,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          shortLabel,
                                          style: AppTextStyles.caption.copyWith(
                                            color: isSelected
                                                ? AppColors.branco
                                                : AppColors.azulProfundo,
                                            fontWeight: isSelected
                                                ? FontWeight.w600
                                                : FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.branco,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.azulClaro),
                        ),
                        child: TextField(
                          onChanged: notifier.setSearchQuery,
                          textAlignVertical: TextAlignVertical.center,
                          maxLines: 1,
                          style: AppTextStyles.bodyMedium,
                          decoration: InputDecoration(
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: AppColors.azulUbs,
                              size: 20,
                            ),
                            prefixIconConstraints: const BoxConstraints(
                              minWidth: 42,
                              minHeight: 44,
                            ),
                            hintText: 'Buscar paciente, CPF ou senha...',
                            hintStyle: AppTextStyles.bodyRegular.copyWith(
                              color: AppColors.cinzaEscuro.withValues(
                                alpha: 0.45,
                              ),
                            ),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 11,
                            ),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _filterPills.map((pill) {
                            final isSelected =
                                queueState.selectedSpecialty == pill;
                            final label = pill == 'Todos'
                                ? 'Todos ($filteredUbsTotal)'
                                : pill;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(99),
                                onTap: () =>
                                    notifier.setSelectedSpecialty(pill),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.azulUbs
                                        : AppColors.branco,
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(
                                      color: isSelected
                                          ? AppColors.azulUbs
                                          : AppColors.azulClaro,
                                    ),
                                  ),
                                  child: Text(
                                    label,
                                    style: AppTextStyles.caption.copyWith(
                                      color: isSelected
                                          ? AppColors.branco
                                          : AppColors.azulUbs,
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  // Resumo rápido da fila (3 mini cards filtrados pela UBS selecionada)
                  Row(
                    children: [
                      Expanded(
                        child: _QuickStatBadge(
                          value: queueState.filteredUbsWaitingCount
                              .toString()
                              .padLeft(2, '0'),
                          label: 'Aguardando',
                          valueColor: AppColors.azulUbs,
                          bgColor: AppColors.cinzaClaro,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _QuickStatBadge(
                          value: queueState.filteredUbsInAttendanceCount
                              .toString()
                              .padLeft(2, '0'),
                          label: 'Atendendo',
                          valueColor: AppColors.verdeSaude,
                          bgColor: AppColors.verdeClaro,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _QuickStatBadge(
                          value: queueState.rooms.isEmpty
                              ? '--'
                              : queueState.rooms
                                    .where((r) => r.isAvailable)
                                    .length
                                    .toString()
                                    .padLeft(2, '0'),
                          label: 'Salas Livres',
                          valueColor: AppColors.azulProfundo,
                          bgColor: AppColors.cinzaClaro,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  // Card 2: Pacientes na Fila
                  SectionCard(
                    title: queueState.isFilteringBySpecificUbs
                        ? 'Fila — ${queueState.selectedUbs}'
                        : 'Pacientes na Fila (Ordem SUS)',
                    children: [
                      if (queueState.isLoading && activeTickets.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: CircularProgressIndicator(
                            color: AppColors.azulUbs,
                          ),
                        )
                      else if (queueState.errorMessage != null &&
                          activeTickets.isEmpty)
                        Column(
                          children: [
                            Text(
                              queueState.errorMessage!,
                              textAlign: TextAlign.center,
                              style: AppTextStyles.bodyRegular.copyWith(
                                color: AppColors.vermelho,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextButton.icon(
                              onPressed: () => notifier.loadQueue(),
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Tentar novamente'),
                            ),
                          ],
                        )
                      else if (activeTickets.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Column(
                            children: [
                              Text(
                                queueState.isFilteringBySpecificUbs
                                    ? 'Nenhum paciente na fila da ${queueState.selectedUbs} para este filtro.'
                                    : 'Nenhum paciente aguardando para este filtro.',
                                textAlign: TextAlign.center,
                                style: AppTextStyles.bodyRegular,
                              ),
                              if (queueState.isFilteringBySpecificUbs) ...[
                                const SizedBox(height: 8),
                                TextButton.icon(
                                  onPressed: () =>
                                      notifier.setSelectedUbs(kAllUbsOption),
                                  icon: const Icon(
                                    Icons.domain_rounded,
                                    size: 18,
                                  ),
                                  label: const Text(
                                    'Ver fila de todas as unidades',
                                  ),
                                ),
                              ],
                            ],
                          ),
                        )
                      else
                        ...activeTickets.map(
                          (ticket) => _PatientQueueCard(
                            ticket: ticket,
                            onTapCard: () {
                              notifier.selectTicketForCall(ticket);
                              context.push('/patient-call');
                            },
                          ),
                        ),
                      const SizedBox(height: 4),
                      FilaFacilButton(
                        label: 'Adicionar Paciente',
                        onPressed: () => context.push('/add-to-queue'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickStatBadge extends StatelessWidget {
  const _QuickStatBadge({
    required this.value,
    required this.label,
    required this.valueColor,
    required this.bgColor,
  });

  final String value;
  final String label;
  final Color valueColor;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.azulClaro, width: 0.8),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontFamily: AppTextStyles.fontFamily,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: AppTextStyles.caption),
        ],
      ),
    );
  }
}

/// Componente `card paciente fila` (`2:37` no Figma) — exibição de consulta/acompanhamento.
class _PatientQueueCard extends StatelessWidget {
  const _PatientQueueCard({
    required this.ticket,
    required this.onTapCard,
  });

  final QueueTicket ticket;
  final VoidCallback onTapCard;

  @override
  Widget build(BuildContext context) {
    final isAttending = ticket.status == QueueStatus.inAttendance;
    final isCalled = ticket.status == QueueStatus.called;
    final isNext = ticket.status == QueueStatus.next;

    final statusBg = (isAttending || isCalled)
        ? AppColors.verdeClaro
        : AppColors.cinzaClaro;
    final statusFg = (isAttending || isCalled)
        ? AppColors.verdeSaude
        : isNext
        ? AppColors.azulUbs
        : AppColors.azulProfundo;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTapCard,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.branco,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.azulClaro),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        flex: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.azulUbs,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            ticket.positionBadge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: AppTextStyles.fontFamily,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.branco,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          ticket.patientName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.cardTitle.copyWith(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  flex: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusBg,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      ticket.status.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        fontSize: 11,
                        color: statusFg,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${ticket.specialty} • ${ticket.room}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.azulUbs,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    ticket.cpf.isNotEmpty
                        ? '${ticket.scheduledTime} • ${PrivacyMask.maskCpf(ticket.cpf)}'
                        : ticket.scheduledTime,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: AppTextStyles.caption.copyWith(
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.local_hospital_outlined,
                  size: 14,
                  color: AppColors.verdeSaude,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    ticket.ubsName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.azulProfundo,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    ticket.priorityLabel,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.azulProfundo,
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Ver detalhes',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.azulUbs,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: AppColors.azulUbs,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
