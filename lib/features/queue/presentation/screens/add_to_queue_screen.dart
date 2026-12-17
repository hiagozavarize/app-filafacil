import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/input_formatters.dart';
import '../../../../core/utils/privacy_mask.dart';
import '../../../../core/widgets/filafacil_button.dart';
import '../../../../core/widgets/filafacil_header.dart';
import '../../../../core/widgets/filafacil_text_field.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/success_dialog.dart';
import '../../../../core/widgets/ubs_select_field.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../domain/entities/patient.dart';
import '../../domain/entities/queue_ticket.dart';
import '../../domain/entities/room.dart';
import '../providers/queue_provider.dart';

/// 06. `menu inicial - adicionar na fila` (Node `11:247` / `92:43` no Figma).
/// Integrada a `GET /api/patients/search` e `POST /api/tickets`.
class AddToQueueScreen extends ConsumerStatefulWidget {
  const AddToQueueScreen({super.key});

  @override
  ConsumerState<AddToQueueScreen> createState() => _AddToQueueScreenState();
}

class _AddToQueueScreenState extends ConsumerState<AddToQueueScreen> {
  final _cadsusSearchController = TextEditingController();
  final _nameController = TextEditingController();
  final _cpfController = TextEditingController();
  final _phoneController = TextEditingController();
  final _susCardController = TextEditingController();
  final _birthController = TextEditingController();
  final _notesController = TextEditingController();

  String? _selectedPatientId;
  String _selectedSpecialty = 'Clínica Geral';
  TicketPriority _selectedPriority = TicketPriority.normal;
  late DateTime _selectedDate;
  late DateTime _displayedMonth;
  late String _selectedUbs;
  String? _selectedRoomId;
  String? _selectedRoomName;
  bool _userManuallyPickedRoom = false;
  String _selectedTime = '08:00';
  bool _isSearchingCadsus = false;
  bool _hasSearchedCadsus = false;
  List<Patient> _cadsusResults = const <Patient>[];

  static const List<String> _shortMonths = <String>[
    'Jan',
    'Fev',
    'Mar',
    'Abr',
    'Mai',
    'Jun',
    'Jul',
    'Ago',
    'Set',
    'Out',
    'Nov',
    'Dez',
  ];

  static const List<String> _specialties = <String>[
    'Clínica Geral',
    'Pediatria',
    'Ginecologia',
    'Odontologia',
  ];

  static const List<String> _timeSlots = <String>[
    '07:00',
    '07:30',
    '08:00',
    '08:30',
    '09:00',
    '09:30',
    '10:00',
    '10:30',
    '11:00',
    '11:30',
    '13:30',
    '14:00',
    '14:30',
    '15:00',
    '15:30',
    '16:00',
    '16:30',
    '17:00',
  ];

  static DateTime _todayInBrazil() {
    final brt = DateTime.now().toUtc().subtract(const Duration(hours: 3));
    return DateTime(brt.year, brt.month, brt.day);
  }

  static String _formatDateLabel(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')} ${_shortMonths[dt.month - 1]} ${dt.year}';
  }

  static String _formatDateIso(DateTime dt) {
    return '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  Future<void> _pickCustomTime() async {
    final parts = _selectedTime.split(':');
    final initHour = parts.length == 2 ? (int.tryParse(parts[0]) ?? 8) : 8;
    final initMin = parts.length == 2 ? (int.tryParse(parts[1]) ?? 0) : 0;

    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initHour, minute: initMin),
      helpText: 'Selecionar horário do agendamento',
      cancelText: 'Cancelar',
      confirmText: 'Confirmar',
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );

    if (picked != null && mounted) {
      setState(() {
        _selectedTime =
            '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      });
    }
  }

  @override
  void initState() {
    super.initState();
    final today = _todayInBrazil();
    _selectedDate = today;
    _displayedMonth = DateTime(today.year, today.month, 1);
    _selectedUbs = ref.read(authProvider).agent.assignedUbs;
    _nameController.addListener(() {
      if (mounted) setState(() {});
    });
    Future<void>.microtask(() {
      if (!mounted) return;
      final current = ref.read(queueProvider);
      if (current.rooms.isEmpty || !current.hasLoadedOnce) {
        ref.read(queueProvider.notifier).loadQueue(silent: true);
      }
    });
  }

  static String _normalizeText(String input) {
    return input
        .toLowerCase()
        .trim()
        .replaceAll('á', 'a')
        .replaceAll('à', 'a')
        .replaceAll('ã', 'a')
        .replaceAll('â', 'a')
        .replaceAll('é', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ô', 'o')
        .replaceAll('õ', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ç', 'c');
  }

  static bool _matchesSpecialty(Room room, String specialty) {
    final roomSpec = _normalizeText(room.specialty);
    final target = _normalizeText(specialty);
    if (roomSpec.contains(target) || target.contains(roomSpec)) return true;
    if (target.contains('clinica') && roomSpec.contains('clinico')) return true;
    if (target.contains('odont') && roomSpec.contains('dent')) return true;
    return false;
  }

  static bool _ticketMatchesRoom(QueueTicket ticket, Room room) {
    if (ticket.roomId != null &&
        ticket.roomId!.trim().isNotEmpty &&
        room.id.trim().isNotEmpty &&
        ticket.roomId!.trim() == room.id.trim()) {
      return true;
    }
    return _normalizeText(ticket.room) == _normalizeText(room.name);
  }

  List<_RoomOption> _buildRoomOptions(QueueState queueState) {
    final sourceRooms = queueState.rooms.isNotEmpty
        ? queueState.rooms
        : Room.defaultFallbackRooms;
    final dateIso = _formatDateIso(_selectedDate);
    final dateLabel = _formatDateLabel(_selectedDate);

    final options = sourceRooms.map((room) {
      final activeTicketsInRoom = queueState.tickets.where(
        (t) => t.status.isActiveInQueue && _ticketMatchesRoom(t, room),
      );
      final inAttendanceNow = activeTicketsInRoom.any(
        (t) =>
            t.status == QueueStatus.inAttendance ||
            t.status == QueueStatus.called,
      );
      final waitingCount = activeTicketsInRoom
          .where(
            (t) =>
                t.status == QueueStatus.waiting || t.status == QueueStatus.next,
          )
          .length;
      final hasSlotConflict = activeTicketsInRoom.any((t) {
        final sameTime = t.scheduledTime.trim() == _selectedTime.trim();
        if (!sameTime) return false;
        final sameIso =
            t.scheduledDateIso != null && t.scheduledDateIso == dateIso;
        final sameLabel = t.scheduledDate.trim() == dateLabel;
        return sameIso || sameLabel;
      });

      final matchesSpec = _matchesSpecialty(room, _selectedSpecialty);
      if (!room.isAvailable) {
        return _RoomOption(
          room: room,
          availability: _RoomAvailability.unavailable,
          statusBadge: 'Indisponível',
          waitingCount: waitingCount,
          matchesSpecialty: matchesSpec,
          unavailableReason: '${room.name} está indisponível no momento.',
        );
      }
      if (hasSlotConflict) {
        return _RoomOption(
          room: room,
          availability: _RoomAvailability.unavailable,
          statusBadge: 'Ocupada $_selectedTime',
          waitingCount: waitingCount,
          matchesSpecialty: matchesSpec,
          unavailableReason:
              '${room.name} já possui agendamento às $_selectedTime em $dateLabel.',
        );
      }
      if (inAttendanceNow) {
        return _RoomOption(
          room: room,
          availability: _RoomAvailability.busyNow,
          statusBadge: 'Em atendimento',
          waitingCount: waitingCount,
          matchesSpecialty: matchesSpec,
        );
      }
      return _RoomOption(
        room: room,
        availability: _RoomAvailability.available,
        statusBadge: 'Disponível',
        waitingCount: waitingCount,
        matchesSpecialty: matchesSpec,
      );
    }).toList();

    options.sort((a, b) {
      if (a.isSelectable != b.isSelectable) {
        return a.isSelectable ? -1 : 1;
      }
      if (a.matchesSpecialty != b.matchesSpecialty) {
        return a.matchesSpecialty ? -1 : 1;
      }
      if (a.availability != b.availability) {
        return a.availability.index.compareTo(b.availability.index);
      }
      return a.waitingCount.compareTo(b.waitingCount);
    });
    return options;
  }

  _RoomOption? _resolveSelectedRoomOption(List<_RoomOption> options) {
    if (_userManuallyPickedRoom && _selectedRoomName != null) {
      for (final opt in options) {
        final sameId =
            _selectedRoomId != null &&
            _selectedRoomId!.isNotEmpty &&
            opt.room.id == _selectedRoomId;
        final sameName =
            _normalizeText(opt.room.name) ==
            _normalizeText(_selectedRoomName!);
        if ((sameId || sameName) && opt.isSelectable) {
          return opt;
        }
      }
    }
    for (final opt in options) {
      if (opt.isSelectable) return opt;
    }
    return null;
  }

  @override
  void dispose() {
    _cadsusSearchController.dispose();
    _nameController.dispose();
    _cpfController.dispose();
    _phoneController.dispose();
    _susCardController.dispose();
    _birthController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _searchCadsus() async {
    final query = _cadsusSearchController.text.trim();
    if (query.length < 2) {
      setState(() {
        _hasSearchedCadsus = false;
        _cadsusResults = const <Patient>[];
      });
      return;
    }
    setState(() {
      _isSearchingCadsus = true;
      _hasSearchedCadsus = false;
    });
    final results = await ref
        .read(queueProvider.notifier)
        .searchPatients(query);
    if (!mounted) return;
    setState(() {
      _isSearchingCadsus = false;
      _hasSearchedCadsus = true;
      _cadsusResults = results;
    });
  }

  void _applyPatientFromCadsus(Patient patient) {
    setState(() {
      _selectedPatientId = patient.id.isNotEmpty ? patient.id : null;
      _nameController.text = patient.name;
      _cpfController.text = formatCpf(patient.cpf);
      if (patient.phone.trim().isNotEmpty) {
        _phoneController.text = formatPhoneBr(patient.phone);
      }
      _susCardController.text = formatSusCard(patient.cartaoSus);
      _birthController.text = formatBirthDateToBr(patient.birthDate);
      _selectedPriority = TicketPriority.fromApi(patient.priorityGroup);
      if (patient.conditions.isNotEmpty &&
          _notesController.text.trim().isEmpty) {
        _notesController.text =
            'Condições CADSUS: ${patient.conditions.join(', ')}';
      }
      _hasSearchedCadsus = false;
      _cadsusResults = const <Patient>[];
    });
  }

  Future<void> _submitRegistration() async {
    FocusScope.of(context).unfocus();
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Informe o nome completo do paciente.'),
          backgroundColor: AppColors.vermelho,
        ),
      );
      return;
    }

    final cpfDigits = digitsOnly(_cpfController.text);
    if (cpfDigits.isNotEmpty && cpfDigits.length != 11) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('CPF incompleto. Informe os 11 dígitos (000.000.000-00).'),
          backgroundColor: AppColors.vermelho,
        ),
      );
      return;
    }

    final rawBirth = _birthController.text.trim();
    if (rawBirth.isNotEmpty && formatBirthDateToIso(rawBirth) == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Data de nascimento inválida. Use o formato dd/mm/aaaa.'),
          backgroundColor: AppColors.vermelho,
        ),
      );
      return;
    }

    final phoneDigits = digitsOnly(_phoneController.text);
    if (phoneDigits.isNotEmpty && phoneDigits.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Telefone incompleto. Informe o DDD + número (ex: (99) 98888-7777).',
          ),
          backgroundColor: AppColors.vermelho,
        ),
      );
      return;
    }

    final dateLabel = _formatDateLabel(_selectedDate);
    final scheduledDateIso = _formatDateIso(_selectedDate);
    final roomOptions = _buildRoomOptions(ref.read(queueProvider));
    final activeRoom = _resolveSelectedRoomOption(roomOptions);
    if (activeRoom == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Nenhuma sala/consultório disponível para esta data e horário. Escolha outro horário.',
          ),
          backgroundColor: AppColors.vermelho,
        ),
      );
      return;
    }

    final created = await ref
        .read(queueProvider.notifier)
        .addPatientToQueue(
          patientId: _selectedPatientId,
          patientName: _nameController.text,
          cpf: _cpfController.text,
          phone: _phoneController.text,
          susCard: _susCardController.text,
          birthDate: rawBirth,
          specialty: _selectedSpecialty,
          ubsName: _selectedUbs,
          roomId: activeRoom.room.id.isNotEmpty ? activeRoom.room.id : null,
          roomName: activeRoom.room.name,
          scheduledDate: dateLabel,
          scheduledDateIso: scheduledDateIso,
          scheduledTime: _selectedTime,
          priority: _selectedPriority,
          notes: _notesController.text,
        );

    if (!mounted) return;

    if (created == null) {
      final error = ref.read(queueProvider).errorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error ?? 'Não foi possível emitir a senha.'),
          backgroundColor: AppColors.vermelho,
        ),
      );
      return;
    }

    await SuccessDialog.show(context, message: 'Adicionado com sucesso!');

    if (mounted) {
      context.pushReplacement('/ticket-receipt');
    }
  }

  @override
  Widget build(BuildContext context) {
    final agent = ref.watch(authProvider).agent;
    final queueState = ref.watch(queueProvider);
    final roomOptions = _buildRoomOptions(queueState);
    final activeRoomOption = _resolveSelectedRoomOption(roomOptions);
    final availableRoomsCount = roomOptions.where((o) => o.isSelectable).length;
    final selectedRoomLabel =
        activeRoomOption?.room.name ?? 'Nenhuma sala disponível';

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
                const Text('Adicionar na Fila', style: AppTextStyles.pageTitle),
                const SizedBox(height: 18),
                // Card 1: Dados do Paciente + Busca CADSUS
                SectionCard(
                  title: 'Dados do Paciente',
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Buscar no CADSUS',
                          style: AppTextStyles.formLabel,
                        ),
                        const SizedBox(height: 6),
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.branco,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.azulClaro),
                          ),
                          child: TextField(
                            key: const Key('cadsus_search_field'),
                            controller: _cadsusSearchController,
                            onSubmitted: (_) => _searchCadsus(),
                            textAlignVertical: TextAlignVertical.center,
                            maxLines: 1,
                            style: AppTextStyles.bodyMedium,
                            decoration: InputDecoration(
                              prefixIcon: const Icon(
                                Icons.person_search_rounded,
                                color: AppColors.azulUbs,
                                size: 20,
                              ),
                              prefixIconConstraints: const BoxConstraints(
                                minWidth: 42,
                                minHeight: 44,
                              ),
                              suffixIcon: _isSearchingCadsus
                                  ? const SizedBox(
                                      width: 42,
                                      height: 44,
                                      child: Center(
                                        child: SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppColors.azulUbs,
                                          ),
                                        ),
                                      ),
                                    )
                                  : IconButton(
                                      key: const Key('cadsus_search_button'),
                                      padding: EdgeInsets.zero,
                                      icon: const Icon(
                                        Icons.search_rounded,
                                        color: AppColors.azulUbs,
                                        size: 20,
                                      ),
                                      onPressed: _searchCadsus,
                                    ),
                              suffixIconConstraints: const BoxConstraints(
                                minWidth: 42,
                                minHeight: 44,
                              ),
                              hintText: 'Nome, CPF ou Cartão SUS...',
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
                      ],
                    ),
                    if (_cadsusResults.isNotEmpty)
                      Container(
                        key: const Key('cadsus_results_container'),
                        decoration: BoxDecoration(
                          color: AppColors.branco,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.azulClaro),
                        ),
                        child: Column(
                          children: List<Widget>.generate(
                            _cadsusResults.take(4).length,
                            (index) {
                              final p = _cadsusResults[index];
                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (index > 0)
                                    Divider(
                                      height: 1,
                                      color: AppColors.azulClaro.withValues(
                                        alpha: 0.35,
                                      ),
                                    ),
                                  _CadsusPatientResultTile(
                                    patient: p,
                                    onTap: () => _applyPatientFromCadsus(p),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      )
                    else if (_hasSearchedCadsus && !_isSearchingCadsus)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.branco,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.azulClaro.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Text(
                          'Nenhum paciente encontrado no CADSUS. Preencha os dados manualmente abaixo.',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.cinzaEscuro.withValues(
                              alpha: 0.85,
                            ),
                          ),
                        ),
                      ),
                    FormQuestionField(
                      label: 'Nome Completo',
                      hintText: 'ex: Benedita Souza Costa',
                      controller: _nameController,
                    ),
                    FormQuestionField(
                      label: 'CPF',
                      hintText: 'ex: 000.000.000-00',
                      controller: _cpfController,
                      keyboardType: TextInputType.number,
                      inputFormatters: const [CpfInputFormatter()],
                    ),
                    FormQuestionField(
                      key: const Key('add_queue_phone_field'),
                      label: 'Telefone / WhatsApp',
                      hintText: 'ex: (99) 98888-7777',
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      inputFormatters: const [PhoneBrInputFormatter()],
                    ),
                    FormQuestionField(
                      label: 'Cartão SUS (CNS)',
                      hintText: 'ex: 892 4410 2981 0001',
                      controller: _susCardController,
                      keyboardType: TextInputType.number,
                      inputFormatters: const [SusCardInputFormatter()],
                    ),
                    FormQuestionField(
                      label: 'Data de Nascimento',
                      hintText: 'ex: dd/mm/aaaa',
                      controller: _birthController,
                      keyboardType: TextInputType.number,
                      inputFormatters: const [DateBrInputFormatter()],
                    ),
                    FormQuestionField(
                      label: 'Observações / Triagem',
                      hintText: 'Queixa principal ou nota de acolhimento',
                      controller: _notesController,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                // Prioridade Legal do SUS
                SectionCard(
                  title: 'Prioridade Legal (SUS)',
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: TicketPriority.values.map((priority) {
                        final isSelected = priority == _selectedPriority;
                        return InkWell(
                          borderRadius: BorderRadius.circular(99),
                          onTap: () =>
                              setState(() => _selectedPriority = priority),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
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
                              priority.shortLabel,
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
                        );
                      }).toList(),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                // Card 2: Especialidade
                SectionCard(
                  title: 'Especialidade',
                  children: _specialties.map((spec) {
                    final isSelected = spec == _selectedSpecialty;
                    return SizedBox(
                      width: 290,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: () => setState(() {
                          _selectedSpecialty = spec;
                          _userManuallyPickedRoom = false;
                        }),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isSelected
                              ? AppColors.azulUbs
                              : AppColors.azulClaro,
                          foregroundColor: AppColors.branco,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(
                          spec,
                          style: const TextStyle(
                            fontFamily: AppTextStyles.fontFamily,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.branco,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),
                // Card 3: Data
                SectionCard(
                  title: 'Data',
                  children: [
                    _MonthCalendarWidget(
                      displayedMonth: _displayedMonth,
                      selectedDate: _selectedDate,
                      onSelectDate: (dt) => setState(() => _selectedDate = dt),
                      onPreviousMonth: () => setState(() {
                        _displayedMonth = DateTime(
                          _displayedMonth.year,
                          _displayedMonth.month - 1,
                          1,
                        );
                      }),
                      onNextMonth: () => setState(() {
                        _displayedMonth = DateTime(
                          _displayedMonth.year,
                          _displayedMonth.month + 1,
                          1,
                        );
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                // Card 4: Local
                SectionCard(
                  title: 'Local',
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    UbsSelectField(
                      selectedUbs: _selectedUbs,
                      onChanged: (ubs) => setState(() => _selectedUbs = ubs),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                // Card 5: Horário
                SectionCard(
                  title: 'Horário',
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: [
                        ..._timeSlots,
                        if (!_timeSlots.contains(_selectedTime)) _selectedTime,
                      ].map((slot) {
                        final isSelected = slot == _selectedTime;
                        return InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => setState(() => _selectedTime = slot),
                          child: Container(
                            width: 98,
                            height: 38,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.azulUbs
                                  : AppColors.branco,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.azulUbs
                                    : AppColors.azulClaro,
                                width: 0.9,
                              ),
                            ),
                            child: Text(
                              slot,
                              style: AppTextStyles.bodyMedium.copyWith(
                                fontSize: 15,
                                color: isSelected
                                    ? AppColors.branco
                                    : AppColors.cinzaEscuro,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    TextButton.icon(
                      key: const Key('pick_custom_time_btn'),
                      onPressed: _pickCustomTime,
                      icon: const Icon(
                        Icons.access_time_rounded,
                        size: 18,
                        color: AppColors.azulUbs,
                      ),
                      label: Text(
                        'Escolher outro horário ($_selectedTime)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.azulUbs,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                // Card 6: Sala / Consultório (por disponibilidade)
                SectionCard(
                  title: 'Sala / Consultório',
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '$availableRoomsCount de ${roomOptions.length} salas disponíveis para $_selectedTime',
                            style: AppTextStyles.caption.copyWith(
                              color: availableRoomsCount > 0
                                  ? AppColors.verdeSucesso
                                  : AppColors.vermelho,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          key: const Key('refresh_rooms_button'),
                          tooltip: 'Atualizar disponibilidade das salas',
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          icon: const Icon(
                            Icons.refresh_rounded,
                            size: 18,
                            color: AppColors.azulUbs,
                          ),
                          onPressed: () => ref
                              .read(queueProvider.notifier)
                              .loadQueue(silent: true),
                        ),
                      ],
                    ),
                    ...roomOptions.map((option) {
                      final isSelected =
                          activeRoomOption != null &&
                          activeRoomOption.room == option.room;
                      return _RoomOptionCard(
                        key: ValueKey<String>(
                          'room_option_${option.room.name}',
                        ),
                        option: option,
                        isSelected: isSelected,
                        onTap: () {
                          if (!option.isSelectable) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  option.unavailableReason ??
                                      'Esta sala não está disponível no momento.',
                                ),
                                backgroundColor: AppColors.vermelho,
                              ),
                            );
                            return;
                          }
                          setState(() {
                            _selectedRoomId = option.room.id;
                            _selectedRoomName = option.room.name;
                            _userManuallyPickedRoom = true;
                          });
                        },
                      );
                    }),
                  ],
                ),
                const SizedBox(height: 18),
                // Card 7: Resumo
                SectionCard(
                  title: 'Resumo',
                  children: [
                    _SummaryRow(
                      label: 'Paciente:',
                      value: _nameController.text.trim().isEmpty
                          ? 'Não informado'
                          : _nameController.text.trim(),
                    ),
                    _SummaryRow(
                      label: 'Prioridade:',
                      value: _selectedPriority.shortLabel,
                      valueColor: AppColors.azulProfundo,
                    ),
                    _SummaryRow(
                      label: 'Especialidade:',
                      value: _selectedSpecialty,
                      valueColor: AppColors.azulUbs,
                    ),
                    _SummaryRow(
                      label: 'Data:',
                      value: _formatDateLabel(_selectedDate),
                    ),
                    _SummaryRow(label: 'Horário:', value: _selectedTime),
                    _SummaryRow(
                      label: 'Sala:',
                      value: selectedRoomLabel,
                      valueColor: activeRoomOption != null
                          ? AppColors.azulUbs
                          : AppColors.vermelho,
                    ),
                    _SummaryRow(label: 'Local:', value: _selectedUbs),
                    const SizedBox(height: 6),
                    FilaFacilButton(
                      label: 'Emitir Senha na Fila',
                      isLoading: queueState.isActionLoading,
                      onPressed: _submitRegistration,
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

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.valueColor = AppColors.cinzaEscuro,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTextStyles.bodyMedium.copyWith(fontSize: 15)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTextStyles.cardTitle.copyWith(
              fontSize: 15,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _MonthCalendarWidget extends StatelessWidget {
  const _MonthCalendarWidget({
    required this.displayedMonth,
    required this.selectedDate,
    required this.onSelectDate,
    required this.onPreviousMonth,
    required this.onNextMonth,
  });

  final DateTime displayedMonth;
  final DateTime selectedDate;
  final ValueChanged<DateTime> onSelectDate;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;

  @override
  Widget build(BuildContext context) {
    const weekdays = <String>['D', 'S', 'T', 'Q', 'Q', 'S', 'S'];
    const monthNames = <String>[
      'Janeiro',
      'Fevereiro',
      'Março',
      'Abril',
      'Maio',
      'Junho',
      'Julho',
      'Agosto',
      'Setembro',
      'Outubro',
      'Novembro',
      'Dezembro',
    ];
    final daysInMonth = DateUtils.getDaysInMonth(
      displayedMonth.year,
      displayedMonth.month,
    );
    // DateTime.weekday: 1 (Seg) .. 7 (Dom). `% 7` deixa Dom = 0, Seg = 1, ..., Sáb = 6.
    final leadingEmptySlots =
        DateTime(displayedMonth.year, displayedMonth.month, 1).weekday % 7;
    final totalCells = leadingEmptySlots + daysInMonth;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.branco,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.azulClaro),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              InkWell(
                key: const Key('calendar_prev_month'),
                borderRadius: BorderRadius.circular(8),
                onTap: onPreviousMonth,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  child: Text(
                    '‹',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.azulUbs,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  '${monthNames[displayedMonth.month - 1]} ${displayedMonth.year}',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              InkWell(
                key: const Key('calendar_next_month'),
                borderRadius: BorderRadius.circular(8),
                onTap: onNextMonth,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  child: Text(
                    '›',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.azulUbs,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: weekdays
                .map(
                  (w) => Expanded(
                    child: Center(
                      child: Text(
                        w,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.azulUbs,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 1.05,
            ),
            itemBuilder: (context, index) {
              if (index < leadingEmptySlots) {
                return const SizedBox.shrink();
              }
              final day = index - leadingEmptySlots + 1;
              final cellDate = DateTime(
                displayedMonth.year,
                displayedMonth.month,
                day,
              );
              final isSelected =
                  cellDate.year == selectedDate.year &&
                  cellDate.month == selectedDate.month &&
                  cellDate.day == selectedDate.day;
              return InkWell(
                key: ValueKey<String>(
                  'calendar_day_${cellDate.year}_${cellDate.month}_$day',
                ),
                borderRadius: BorderRadius.circular(8),
                onTap: () => onSelectDate(cellDate),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.azulUbs : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$day',
                    style: AppTextStyles.bodyRegular.copyWith(
                      color: isSelected
                          ? AppColors.branco
                          : AppColors.cinzaEscuro,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w400,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CadsusPatientResultTile extends StatelessWidget {
  const _CadsusPatientResultTile({
    required this.patient,
    required this.onTap,
  });

  final Patient patient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cpf = PrivacyMask.maskCpf(patient.cpf);
    final cns = PrivacyMask.maskSusCard(patient.cartaoSus);
    final birth = formatBirthDateToBr(patient.birthDate);
    final details = <String>[
      if (cpf.isNotEmpty) 'CPF: $cpf',
      if (cns.isNotEmpty) 'CNS: $cns',
      if (birth.isNotEmpty) 'Nasc.: $birth',
    ];

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    patient.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.azulProfundo,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  if (details.isEmpty)
                    Text(
                      'Paciente cadastrado no CADSUS',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.cinzaEscuro.withValues(alpha: 0.75),
                      ),
                    )
                  else
                    Wrap(
                      spacing: 10,
                      runSpacing: 2,
                      children: details
                          .map(
                            (info) => Text(
                              info,
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.cinzaEscuro.withValues(
                                  alpha: 0.85,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            const Icon(
              Icons.add_circle_outline_rounded,
              color: AppColors.azulUbs,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

enum _RoomAvailability { available, busyNow, unavailable }

class _RoomOption {
  const _RoomOption({
    required this.room,
    required this.availability,
    required this.statusBadge,
    required this.waitingCount,
    required this.matchesSpecialty,
    this.unavailableReason,
  });

  final Room room;
  final _RoomAvailability availability;
  final String statusBadge;
  final int waitingCount;
  final bool matchesSpecialty;
  final String? unavailableReason;

  bool get isSelectable => availability != _RoomAvailability.unavailable;
}

class _RoomOptionCard extends StatelessWidget {
  const _RoomOptionCard({
    super.key,
    required this.option,
    required this.isSelected,
    required this.onTap,
  });

  final _RoomOption option;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final room = option.room;
    final (badgeBg, badgeFg) = switch (option.availability) {
      _RoomAvailability.available => (
        AppColors.verdeClaro,
        AppColors.verdeSucesso,
      ),
      _RoomAvailability.busyNow => (
        AppColors.amarelo.withValues(alpha: 0.22),
        AppColors.azulProfundo,
      ),
      _RoomAvailability.unavailable => (
        AppColors.vermelho.withValues(alpha: 0.12),
        AppColors.vermelho,
      ),
    };

    final borderColor = !option.isSelectable
        ? AppColors.cinzaEscuro.withValues(alpha: 0.2)
        : isSelected
        ? AppColors.azulUbs
        : AppColors.azulClaro;

    final cardBg = !option.isSelectable
        ? AppColors.cinzaClaro.withValues(alpha: 0.7)
        : isSelected
        ? AppColors.azulUbs.withValues(alpha: 0.08)
        : AppColors.branco;

    final subtitleParts = <String>[
      room.specialty,
      if (room.currentDoctor != null && room.currentDoctor!.isNotEmpty)
        room.currentDoctor!,
      if (option.waitingCount > 0) '${option.waitingCount} na fila',
    ];

    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: borderColor,
              width: isSelected ? 1.5 : 0.9,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    !option.isSelectable
                        ? Icons.block_rounded
                        : isSelected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    size: 19,
                    color: !option.isSelectable
                        ? AppColors.vermelho
                        : isSelected
                        ? AppColors.azulUbs
                        : AppColors.cinzaEscuro.withValues(alpha: 0.5),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      room.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: option.isSelectable
                            ? AppColors.azulProfundo
                            : AppColors.cinzaEscuro.withValues(alpha: 0.55),
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    flex: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        option.statusBadge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          color: badgeFg,
                          fontWeight: FontWeight.w700,
                          fontSize: 10.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (subtitleParts.isNotEmpty) ...[
                const SizedBox(height: 3),
                Padding(
                  padding: const EdgeInsets.only(left: 27),
                  child: Text(
                    subtitleParts.join(' • '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.cinzaEscuro.withValues(
                        alpha: option.isSelectable ? 0.8 : 0.5,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
