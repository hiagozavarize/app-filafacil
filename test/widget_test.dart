import 'dart:typed_data';

import 'package:filafacil_ubs/core/router/app_router.dart';
import 'package:filafacil_ubs/core/services/file_export_service.dart';
import 'package:filafacil_ubs/core/services/whatsapp_service.dart';
import 'package:filafacil_ubs/core/utils/input_formatters.dart';
import 'package:filafacil_ubs/core/utils/privacy_mask.dart';
import 'package:filafacil_ubs/core/widgets/ubs_select_field.dart';
import 'package:filafacil_ubs/features/auth/data/repositories/auth_repository.dart';
import 'package:filafacil_ubs/features/auth/domain/entities/health_agent.dart';
import 'package:filafacil_ubs/features/auth/presentation/providers/auth_provider.dart';
import 'package:filafacil_ubs/features/auth/presentation/screens/login_screen.dart';
import 'package:filafacil_ubs/features/auth/presentation/screens/register_screen.dart';
import 'package:filafacil_ubs/features/history/data/repositories/history_repository.dart';
import 'package:filafacil_ubs/features/history/presentation/providers/history_provider.dart';
import 'package:filafacil_ubs/features/home/presentation/screens/home_screen.dart';
import 'package:filafacil_ubs/features/queue/data/repositories/queue_repository.dart';
import 'package:filafacil_ubs/features/queue/domain/entities/queue_ticket.dart';
import 'package:filafacil_ubs/features/queue/domain/entities/room.dart';
import 'package:filafacil_ubs/features/queue/presentation/providers/queue_provider.dart';
import 'package:filafacil_ubs/features/queue/presentation/screens/add_to_queue_screen.dart';
import 'package:filafacil_ubs/features/queue/presentation/screens/consult_queue_screen.dart';
import 'package:filafacil_ubs/features/queue/presentation/screens/patient_call_screen.dart';
import 'package:filafacil_ubs/features/queue/presentation/screens/ticket_receipt_screen.dart';
import 'package:filafacil_ubs/features/stats/data/repositories/stats_repository.dart';
import 'package:filafacil_ubs/features/stats/domain/entities/dashboard_stats.dart';
import 'package:filafacil_ubs/features/stats/presentation/providers/stats_provider.dart';
import 'package:filafacil_ubs/features/stats/presentation/screens/stats_screen.dart';
import 'package:filafacil_ubs/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _FakeFileExportService implements IFileExportService {
  String? lastFileName;
  String? lastMimeType;
  Uint8List? lastBytes;

  @override
  Future<ExportedFileResult> exportBytes({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    lastBytes = bytes;
    lastFileName = fileName;
    lastMimeType = mimeType;
    return ExportedFileResult(
      fileName: fileName,
      savedLocation: 'Download/$fileName',
      mimeType: mimeType,
      localFilePath: '/tmp/$fileName',
      savedDirectly: true,
    );
  }

  @override
  Future<void> shareFile({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    String? localFilePath,
    String? subject,
  }) async {}
}

class _FakeWhatsAppService implements IWhatsAppService {
  String? lastNormalizedPhone;
  String? lastMessage;

  @override
  Future<bool> sendMessage({
    required String normalizedPhone,
    required String message,
  }) async {
    lastNormalizedPhone = normalizedPhone;
    lastMessage = message;
    return true;
  }
}

void main() {
  testWidgets(
    'FilaFacilApp renderiza Tela Inicial (Splash) única e navega ao Login',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(MockAuthRepository()),
            queueRepositoryProvider.overrideWithValue(MockQueueRepository()),
          ],
          child: const FilaFacilApp(),
        ),
      );

      expect(find.byKey(const Key('splash_logo_image')), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      expect(find.text('Fazer Login'), findsOneWidget);
      expect(find.text('CPF ou E-mail:'), findsOneWidget);
      expect(find.text('Senha:'), findsOneWidget);
    },
  );

  test(
    'QueueNotifier carrega fila, emite senha prioritária e conclui atendimento',
    () async {
      final container = ProviderContainer(
        overrides: [
          queueRepositoryProvider.overrideWithValue(MockQueueRepository()),
        ],
      );
      addTearDown(container.dispose);

      await container.read(queueProvider.notifier).loadQueue();
      expect(container.read(queueProvider).activeFilteredTickets.length, 4);

      final created = await container
          .read(queueProvider.notifier)
          .addPatientToQueue(
            patientName: 'Benedita Souza Costa',
            cpf: '389.220.198-10',
            susCard: '892441029810001',
            birthDate: '12/03/1940',
            specialty: 'Pediatria',
            ubsName: 'UBS Centro',
            scheduledDate: '20 Nov 2026',
            scheduledTime: '09:00',
            priority: TicketPriority.preferencial80,
          );

      expect(created, isNotNull);
      expect(created!.patientName, 'Benedita Souza Costa');
      expect(created.priority, TicketPriority.preferencial80);
      expect(created.room, 'Consultorio 04');
      expect(container.read(queueProvider).activeFilteredTickets.length, 5);

      final called = await container
          .read(queueProvider.notifier)
          .callTicket(
            ticketId: created.id,
            roomName: 'Consultorio 04',
            doctorName: 'Dra. Helena',
          );
      expect(called?.status, QueueStatus.called);

      final started = await container
          .read(queueProvider.notifier)
          .startAttendance(created.id);
      expect(started, isTrue);

      final finished = await container
          .read(queueProvider.notifier)
          .finishAttendance(
            ticketId: created.id,
            cid10: 'I10',
            notes: 'Paciente medicada e orientada.',
          );
      expect(finished, isTrue);
      expect(container.read(queueProvider).activeFilteredTickets.length, 4);
    },
  );

  test(
    'Schemas da API backend-filafacil são deserializados corretamente',
    () {
      final agent = HealthAgent.fromJson(const <String, dynamic>{
        'id': 'c1a2b3c4',
        'name': 'Dra. Juliana Mendes',
        'email': 'juliana.mendes@ubs.saude.gov.br',
        'cpf': '512.774.920-33',
        'phone': '(98) 98877-6655',
        'role': 'MEDICO',
        'cns': '712982311020049',
        'unitName': 'UBS Vila Esperança',
        'registration': 'CRM-MA 12345',
      });

      expect(agent.assignedUbs, 'UBS Vila Esperança');
      expect(agent.roleDisplayLabel, 'Médico(a)');
      expect(agent.toProfileUpdateJson()['unitName'], 'UBS Vila Esperança');

      final ticket = QueueTicket.fromJson(const <String, dynamic>{
        'id': 't1a2b3c4',
        'code': 'PRE-001',
        'patientName': 'Benedita Souza Costa',
        'cpf': '389.220.198-10',
        'cartaoSus': '892441029810001',
        'priority': 'PREFERENCIAL_80',
        'status': 'IN_PROGRESS',
        'specialty': 'Clinica Geral',
        'roomName': 'Consultorio 01',
        'doctorName': 'Dra. Juliana Mendes',
        'waitTimeMinutes': 14,
        'serviceDurationMinutes': 18,
        'cid10': 'I10',
        'notes': 'Consulta de rotina realizada.',
        'createdAt': '2026-11-20T12:30:00.000Z',
      });

      expect(ticket.ticketCode, 'PRE-001');
      expect(ticket.priority, TicketPriority.preferencial80);
      expect(ticket.status, QueueStatus.inAttendance);
      expect(ticket.room, 'Consultorio 01');

      final ticketWithBirth = ticket.copyWith(
        birthDate: '12/03/1940',
        scheduledDateIso: '2026-11-20',
      );
      final payload = ticketWithBirth.toCreateTicketPayload();
      expect(payload['priority'], 'PREFERENCIAL_80');
      expect(payload['specialCondition'], 'Idoso 80+');
      expect(payload['cartaoSus'], '892441029810001');
      expect(payload['birthDate'], '1940-03-12');
      expect(payload['service'], 'Clinica Geral');
      expect(payload['scheduledDate'], '2026-11-20');

      // Verifica parse de status reais em português do backend Prisma
      expect(QueueStatus.fromApi('EM_ATENDIMENTO'), QueueStatus.inAttendance);
      expect(QueueStatus.fromApi('CHAMADO'), QueueStatus.called);
      expect(QueueStatus.fromApi('AGUARDANDO'), QueueStatus.waiting);
      expect(QueueStatus.fromApi('FINALIZADO'), QueueStatus.completed);
      expect(QueueStatus.fromApi('AUSENTE'), QueueStatus.absent);

      final stats = DashboardStats.fromApi(
        dashboardJson: const <String, dynamic>{
          'waitingCount': 5,
          'inProgressCount': 2,
          'finishedTodayCount': 18,
          'absentCount': 1,
          'averageWaitTimeMinutes': 14.5,
          'withinSusGoalPercentage': 92.5,
          'byPriority': <String, dynamic>{
            'NORMAL': 2,
            'PREFERENCIAL_80': 1,
          },
        },
      );

      expect(stats.activeNowCount, 7);
      expect(stats.finishedCount, 18);
      expect(stats.withinSusGoalPercentage, 92.5);
      expect(stats.byPriority['PREFERENCIAL_80'], 1);

      // Valida o formato real retornado pelo StatsService do backend em produção
      final realProdStats = DashboardStats.fromApi(
        dashboardJson: const <String, dynamic>{
          'totalWaiting': 6,
          'totalAttendedToday': 24,
          'totalAbsentToday': 2,
          'totalInConsultation': 3,
          'averageWaitMinutes': 12,
          'isSusTargetMet': true,
          'absenteeismRate': 6.3,
          'punctualityPercent': 94,
          'byPriority': <String, dynamic>{
            'URGENTE': 1,
            'PREFERENCIAL': 2,
            'NORMAL': 3,
          },
        },
        reportJson: const <String, dynamic>{
          'period': 'today',
          'totalAttended': 24,
          'totalWaiting': 6,
          'totalAbsent': 2,
          'averageWaitMinutes': 12,
          'targetMet': true,
          'absenteeismRate': 7.7,
          'bySpecialty': <Map<String, dynamic>>[
            {'specialty': 'Clínico Geral', 'count': 15, 'percentage': 62.5},
            {'specialty': 'Pediatria', 'count': 9, 'percentage': 37.5},
          ],
          'hourlyDistribution': <Map<String, dynamic>>[
            {'hour': '08:00', 'count': 10},
            {'hour': '14:00', 'count': 14},
          ],
        },
      );

      expect(realProdStats.waitingCount, 6);
      expect(realProdStats.inProgressCount, 3);
      expect(realProdStats.activeNowCount, 9);
      expect(realProdStats.finishedCount, 24);
      expect(realProdStats.absentCount, 2);
      expect(realProdStats.averageWaitTimeMinutes, 12);
      expect(realProdStats.withinSusGoalPercentage, 94);
      expect(realProdStats.absenceRatePercentage, 7.7);
      expect(realProdStats.bySpecialty.first.name, 'Clínico Geral');
      expect(realProdStats.hourlyFlow.first.hour, '08h');
    },
  );

  test('StatsNotifier e HistoryNotifier carregam dados da API', () async {
    final container = ProviderContainer(
      overrides: [
        queueRepositoryProvider.overrideWithValue(MockQueueRepository()),
        statsRepositoryProvider.overrideWithValue(MockStatsRepository()),
        historyRepositoryProvider.overrideWithValue(MockHistoryRepository()),
      ],
    );
    addTearDown(container.dispose);

    await container.read(statsProvider.notifier).loadStats();
    expect(container.read(statsProvider).stats.finishedCount, 18);

    await container.read(historyProvider.notifier).loadHistory();
    expect(container.read(historyProvider).filteredRecords.length, 3);
  });

  testWidgets(
    'ConsultQueueScreen e PatientCallScreen exibem fila e detalhes sem opções de chamar próximo ou chamar na TV',
    (WidgetTester tester) async {
      final mockRepo = MockQueueRepository();
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(MockAuthRepository()),
          queueRepositoryProvider.overrideWithValue(mockRepo),
        ],
      );
      addTearDown(container.dispose);

      await container.read(queueProvider.notifier).loadQueue();

      final router = GoRouter(
        initialLocation: '/consult-queue',
        routes: [
          GoRoute(
            path: '/consult-queue',
            builder: (_, _) => const ConsultQueueScreen(),
          ),
          GoRoute(
            path: '/patient-call',
            builder: (_, _) => const PatientCallScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Não deve haver botões de chamar próximo da fila ou chamar paciente
      expect(find.text('Chamar Próximo da Fila'), findsNothing);
      expect(find.text('Chamar'), findsNothing);
      expect(find.text('Adicionar Paciente'), findsOneWidget);

      // Abre os detalhes de um paciente na fila
      await tester.ensureVisible(find.text('Ver detalhes').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver detalhes').first);
      await tester.pumpAndSettle();

      expect(find.text('Detalhes na Fila'), findsOneWidget);
      expect(find.text('SENHA AGENDADA NA FILA'), findsOneWidget);
      expect(find.text('Chamar no Painel da TV'), findsNothing);
      expect(find.text('Chamar Novamente no Painel'), findsNothing);
      expect(find.text('Ver Comprovante da Senha'), findsOneWidget);

      await tester.ensureVisible(find.text('Voltar para a Fila'));
      await tester.tap(find.text('Voltar para a Fila'));
      await tester.pumpAndSettle();

      expect(find.text('Consultar Fila'), findsOneWidget);
    },
  );

  testWidgets(
    'HomeScreen renderiza conta ADM com nome longo em tela estreita sem overflow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(MockAuthRepository()),
          queueRepositoryProvider.overrideWithValue(MockQueueRepository()),
        ],
      );
      addTearDown(container.dispose);

      await tester.runAsync(() async {
        await container
            .read(authProvider.notifier)
            .updateProfile(
              const HealthAgent(
                id: 'adm-01',
                name: 'Administrador Geral do Sistema UBS',
                cpf: '000.000.000-00',
                email: 'admin@ubs.saude.gov.br',
                phone: '(98) 99999-0000',
                cns: '700000000000001',
                role: 'ADMIN',
                assignedUbs: 'UBS Centro Integrado de Saúde',
              ),
            );
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Administrador'), findsOneWidget);
    },
  );

  test('Formatadores de CPF, Data de Nascimento e Cartão SUS funcionam corretamente', () {
    expect(formatCpf('38922019810'), '389.220.198-10');
    expect(formatDateBrDigits('12031940'), '12/03/1940');
    expect(formatBirthDateToBr('1940-03-12T00:00:00.000Z'), '12/03/1940');
    expect(formatBirthDateToIso('12/03/1940'), '1940-03-12');
    expect(formatBirthDateToIso('31/02/1990'), isNull);
    expect(formatSusCard('892441029810001'), '892 4410 2981 0001');
  });

  testWidgets(
    'LoginScreen permite alternar visualização da senha e opção Manter-se conectado',
    (WidgetTester tester) async {
      final mockAuthRepo = MockAuthRepository();
      final router = GoRouter(
        initialLocation: '/login',
        routes: [
          GoRoute(
            path: '/login',
            builder: (_, _) => const LoginScreen(),
          ),
          GoRoute(
            path: '/home',
            builder: (_, _) => const Scaffold(body: Text('Home')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authRepositoryProvider.overrideWithValue(mockAuthRepo)],
          child: MaterialApp.router(routerConfig: router),
        ),
      );

      // Por padrão a senha vem oculta e "Manter-se conectado" vem marcado
      final passwordFieldBefore = tester.widget<TextField>(
        find.byType(TextField).at(1),
      );
      expect(passwordFieldBefore.obscureText, isTrue);
      expect(find.text('Manter-se conectado'), findsOneWidget);

      // Clica no ícone de olho para mostrar a senha
      await tester.tap(find.byKey(const Key('toggle_password_visibility')));
      await tester.pump();
      final passwordFieldAfter = tester.widget<TextField>(
        find.byType(TextField).at(1),
      );
      expect(passwordFieldAfter.obscureText, isFalse);

      // Desmarca "Manter-se conectado" e faz login
      await tester.tap(find.byKey(const Key('remember_me_toggle')));
      await tester.pump();

      await tester.enterText(
        find.byType(TextField).at(0),
        'admin@ubs.saude.gov.br',
      );
      await tester.enterText(find.byType(TextField).at(1), '123456');
      await tester.tap(find.text('Fazer Login'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(mockAuthRepo.lastRememberMe, isFalse);
      expect(await mockAuthRepo.hasSavedToken(), isFalse);
      expect(find.text('Home'), findsOneWidget);
    },
  );

  testWidgets(
    'AddToQueueScreen lista todas as UBS mapeadas de Imperatriz no campo Local com busca',
    (WidgetTester tester) async {
      expect(kDefaultUbsUnits.length, greaterThanOrEqualTo(40));
      expect(
        kDefaultUbsUnits,
        containsAll(<String>[
          'UBS Cafeteira (Maria das Graças Viana)',
          'UBS Vila Lobão',
          'UBS Três Poderes',
          'UBS Lagoa Verde (Zona Rural)',
        ]),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(MockAuthRepository()),
            queueRepositoryProvider.overrideWithValue(MockQueueRepository()),
          ],
          child: const MaterialApp(home: AddToQueueScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('ubs_select_tap')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ubs_select_tap')));
      await tester.pumpAndSettle();

      expect(find.text('Selecionar UBS — Imperatriz (MA)'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('ubs_search_input')),
        'Cafeteira',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('UBS Cafeteira (Maria das Graças Viana)'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.descendant(
          of: find.byKey(const Key('ubs_select_tap')),
          matching: find.text('UBS Cafeteira (Maria das Graças Viana)'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'StatsScreen permite escolher PDF ou CSV e gera arquivo para download',
    (WidgetTester tester) async {
      final fakeExporter = _FakeFileExportService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(MockAuthRepository()),
            queueRepositoryProvider.overrideWithValue(MockQueueRepository()),
            statsRepositoryProvider.overrideWithValue(MockStatsRepository()),
            fileExportServiceProvider.overrideWithValue(fakeExporter),
          ],
          child: const MaterialApp(home: StatsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Exportar Relatório'));
      await tester.tap(find.text('Exportar Relatório'));
      await tester.pumpAndSettle();

      expect(find.text('Relatório em PDF (.pdf)'), findsOneWidget);
      expect(find.text('Planilha CSV (.csv)'), findsOneWidget);

      await tester.tap(find.text('Relatório em PDF (.pdf)'));
      await tester.pumpAndSettle();

      expect(fakeExporter.lastMimeType, 'application/pdf');
      expect(fakeExporter.lastFileName, endsWith('.pdf'));
      expect(fakeExporter.lastBytes, isNotEmpty);
      expect(find.textContaining('Arquivo salvo em Download/'), findsOneWidget);
    },
  );

  testWidgets(
    'TicketReceiptScreen formata contato do paciente, gera mensagem padrão e envia senha pelo WhatsApp',
    (WidgetTester tester) async {
      expect(
        WhatsAppMessageHelper.normalizeBrazilPhone('(99) 98412-5590'),
        '5599984125590',
      );
      expect(
        WhatsAppMessageHelper.normalizeBrazilPhone('5599984125590'),
        '5599984125590',
      );
      expect(WhatsAppMessageHelper.normalizeBrazilPhone('12345'), isNull);
      expect(formatPhoneBr('+5599984125590'), '(99) 98412-5590');

      final fakeWhatsApp = _FakeWhatsAppService();
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(MockAuthRepository()),
          queueRepositoryProvider.overrideWithValue(MockQueueRepository()),
          whatsAppServiceProvider.overrideWithValue(fakeWhatsApp),
        ],
      );
      addTearDown(container.dispose);

      QueueTicket? created;
      await tester.runAsync(() async {
        created = await container
            .read(queueProvider.notifier)
            .addPatientToQueue(
              patientName: 'Raimundo Nonato Lima',
              cpf: '412.889.102-44',
              birthDate: '15/06/1975',
              specialty: 'Clínica Geral',
              ubsName: 'UBS Vila Lobão',
              scheduledDate: '03 Dez 2026',
              scheduledTime: '08:30',
            );
      });
      expect(created, isNotNull);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: TicketReceiptScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Verifica se a mensagem padrão de confirmação foi gerada com os dados do agendamento
      final messageField = tester.widget<TextField>(
        find.byKey(const Key('receipt_whatsapp_message_field')),
      );
      expect(
        messageField.controller?.text,
        allOf(
          contains('Raimundo Nonato Lima'),
          contains(created!.ticketCode),
          contains('UBS Vila Lobão'),
          contains('03 Dez 2026 às 08:30'),
        ),
      );

      // Digita o contato do paciente no comprovante e verifica a máscara
      final phoneInputFinder = find.descendant(
        of: find.byKey(const Key('receipt_whatsapp_phone_field')),
        matching: find.byType(TextField),
      );
      await tester.ensureVisible(phoneInputFinder);
      await tester.pumpAndSettle();
      await tester.enterText(phoneInputFinder, '99984125590');
      await tester.pump();

      final phoneFieldWidget = tester.widget<TextField>(phoneInputFinder);
      expect(phoneFieldWidget.controller?.text, '(99) 98412-5590');

      // Antes de clicar no botão, o WhatsApp não deve ter sido aberto
      expect(fakeWhatsApp.lastNormalizedPhone, isNull);

      // Clica em Enviar Senha pelo WhatsApp (redireciona para o WhatsApp com mensagem pré-pronta)
      final sendButtonFinder = find.byKey(const Key('send_whatsapp_button'));
      await tester.ensureVisible(sendButtonFinder);
      await tester.pumpAndSettle();
      await tester.tap(sendButtonFinder);
      await tester.pumpAndSettle();

      expect(fakeWhatsApp.lastNormalizedPhone, '5599984125590');
      expect(
        fakeWhatsApp.lastMessage,
        allOf(
          contains('Raimundo Nonato Lima'),
          contains(created!.ticketCode),
          contains('UBS Vila Lobão'),
          contains('03 Dez 2026 às 08:30'),
          contains(
            'Seu agendamento na fila pelo *FilaFácil UBS* está confirmado!',
          ),
        ),
      );
      expect(
        find.textContaining('Redirecionando ao WhatsApp para enviar a senha'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Agendamento preserva exatamente a data, o horário (UTC->BRT) e a UBS selecionada',
    (WidgetTester tester) async {
      // 1. O backend atual (TicketService.createTicket) salva o horário BRT somando +3h em UTC
      // (ex.: 11:30 BRT -> 14:30:00.000Z). O app deve converter UTC -> BRT (-3h) e recuperar 11:30!
      // Também testa a persistência da UBS selecionada em `notes` quando o backend não retorna `unitName`.
      const draftWithUbs = QueueTicket(
        id: 'draft-1',
        positionNumber: 1,
        ticketCode: '',
        protocol: '',
        patientName: 'Francisca Alves',
        cpf: '111.222.333-44',
        birthDate: '10/05/1980',
        age: 46,
        susCard: '892441029810001',
        specialty: 'Clínica Geral',
        room: 'Consultório 01',
        ubsName: 'UBS Cafeteira (Maria das Graças Viana)',
        scheduledDate: '16 Dez 2026',
        scheduledDateIso: '2026-12-16',
        scheduledTime: '11:30',
        priorityLabel: 'Atendimento Regular',
        triageNotes: 'Dor lombar',
        status: QueueStatus.waiting,
      );

      final payload = draftWithUbs.toCreateTicketPayload();
      expect(payload['scheduledDate'], '2026-12-16');
      expect(payload['selectedDate'], '2026-12-16');
      expect(payload['scheduledTime'], '11:30');
      expect(payload['selectedTime'], '11:30');
      expect(
        payload['notes'],
        'Unidade: UBS Cafeteira (Maria das Graças Viana) • Dor lombar',
      );

      // Simula retorno do backend SEM `unitName` e com `scheduledAt` em UTC (+3h = 14:30Z)
      final apiTicket = QueueTicket.fromJson(<String, dynamic>{
        'id': 'sched-utc-01',
        'code': 'NOR-015',
        'patientName': 'Francisca Alves',
        'priority': 'NORMAL',
        'status': 'AGUARDANDO',
        'serviceLabel': 'Clínica Geral',
        'notes': payload['notes'],
        'scheduledAt': '2026-12-16T14:30:00.000Z',
        'createdAt': '2026-12-16T14:00:00.000Z',
      });
      expect(apiTicket.scheduledDate, '16 Dez 2026');
      expect(apiTicket.scheduledDateIso, '2026-12-16');
      expect(apiTicket.scheduledTime, '11:30');
      expect(apiTicket.ubsName, 'UBS Cafeteira (Maria das Graças Viana)');
      expect(apiTicket.triageNotes, 'Dor lombar');

      // Verifica também formato legado de observação e virada de dia UTC (22:00 BRT = 01:00Z do dia seguinte)
      final lateTicket = QueueTicket.fromJson(const <String, dynamic>{
        'id': 'sched-utc-02',
        'code': 'NOR-016',
        'patientName': 'João Pedro',
        'priority': 'NORMAL',
        'status': 'AGUARDANDO',
        'notes': 'Agendamento 16 Dez 2026 às 22:00 (UBS Vila Lobão)',
        'scheduledAt': '2026-12-17T01:00:00.000Z',
      });
      expect(lateTicket.scheduledDate, '16 Dez 2026');
      expect(lateTicket.scheduledTime, '22:00');
      expect(lateTicket.ubsName, 'UBS Vila Lobão');

      // 2. Testa fluxo completo na tela AddToQueueScreen selecionando outro mês, último dia e horário 14:30
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(MockAuthRepository()),
          queueRepositoryProvider.overrideWithValue(MockQueueRepository()),
        ],
      );
      addTearDown(container.dispose);

      final router = GoRouter(
        initialLocation: '/add-to-queue',
        routes: [
          GoRoute(
            path: '/add-to-queue',
            builder: (_, _) => const AddToQueueScreen(),
          ),
          GoRoute(
            path: '/ticket-receipt',
            builder: (_, _) => const TicketReceiptScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Preenche nome do paciente
      await tester.enterText(
        find.byType(TextField).at(1),
        'Antônio Marcos Ferreira',
      );
      await tester.pump();

      // Avança para o próximo mês no calendário e seleciona o último dia do mês (ex: 31)
      final brtNow = DateTime.now().toUtc().subtract(const Duration(hours: 3));
      final nextMonth = DateTime(brtNow.year, brtNow.month + 1, 1);
      final targetDay = DateUtils.getDaysInMonth(
        nextMonth.year,
        nextMonth.month,
      );

      final nextMonthBtn = find.byKey(const Key('calendar_next_month'));
      await tester.ensureVisible(nextMonthBtn);
      await tester.pumpAndSettle();
      await tester.tap(nextMonthBtn);
      await tester.pumpAndSettle();

      final dayKey = ValueKey<String>(
        'calendar_day_${nextMonth.year}_${nextMonth.month}_$targetDay',
      );
      await tester.ensureVisible(find.byKey(dayKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(dayKey));
      await tester.pumpAndSettle();

      // Seleciona horário 14:30
      final slotFinder = find.text('14:30');
      await tester.ensureVisible(slotFinder);
      await tester.pumpAndSettle();
      await tester.tap(slotFinder);
      await tester.pumpAndSettle();

      // Emite a senha
      final submitBtn = find.text('Emitir Senha na Fila');
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      // Fecha o diálogo de sucesso ("OK")
      if (find.text('OK').evaluate().isNotEmpty) {
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
      }

      final saved = container.read(queueProvider).latestCreatedTicket;
      expect(saved, isNotNull);
      expect(saved!.scheduledTime, '14:30');
      expect(
        saved.scheduledDateIso,
        '${nextMonth.year.toString().padLeft(4, '0')}-${nextMonth.month.toString().padLeft(2, '0')}-${targetDay.toString().padLeft(2, '0')}',
      );
      expect(
        saved.scheduledDate,
        startsWith('${targetDay.toString().padLeft(2, '0')} '),
      );
    },
  );

  testWidgets(
    'Busca pelo CADSUS em AddToQueueScreen exibe campo e resultados alinhados e preenche paciente',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(MockAuthRepository()),
            queueRepositoryProvider.overrideWithValue(MockQueueRepository()),
          ],
          child: const MaterialApp(home: AddToQueueScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final searchField = find.byKey(const Key('cadsus_search_field'));
      expect(searchField, findsOneWidget);
      final searchWidget = tester.widget<TextField>(searchField);
      expect(searchWidget.textAlignVertical, TextAlignVertical.center);

      await tester.enterText(searchField, 'Benedita');
      await tester.tap(find.byKey(const Key('cadsus_search_button')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('cadsus_results_container')), findsOneWidget);
      expect(find.text('Benedita Souza Costa'), findsOneWidget);
      expect(find.text('CPF: ***.220.198-**'), findsOneWidget);
      expect(find.text('CNS: 892 **** **** 0001'), findsOneWidget);
      expect(find.text('Nasc.: 12/03/1940'), findsOneWidget);

      await tester.tap(find.text('Benedita Souza Costa'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('cadsus_results_container')), findsNothing);
      expect(find.text('389.220.198-10'), findsOneWidget);
      expect(find.text('(98) 99123-4567'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AddToQueueScreen permite escolher sala/consultório disponível e bloqueia salas indisponíveis',
    (WidgetTester tester) async {
      // 1. Verifica mapeamento do formato real de /api/rooms do backend Prisma
      final parsedRoom = Room.fromJson(const <String, dynamic>{
        'id': 'room-ped-1',
        'name': 'Consultório 04',
        'label': 'Consultório Pediátrico',
        'defaultService': 'PEDIATRIA',
        'assignedProfessional': 'Dra. Helena Silva',
      });
      expect(parsedRoom.specialty, 'Pediatria');
      expect(parsedRoom.currentDoctor, 'Dra. Helena Silva');
      expect(parsedRoom.isAvailable, isTrue);

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final customRepo = _CustomRoomsQueueRepository();
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(MockAuthRepository()),
          queueRepositoryProvider.overrideWithValue(customRepo),
        ],
      );
      addTearDown(container.dispose);

      final router = GoRouter(
        initialLocation: '/add-to-queue',
        routes: [
          GoRoute(
            path: '/add-to-queue',
            builder: (_, _) => const AddToQueueScreen(),
          ),
          GoRoute(
            path: '/ticket-receipt',
            builder: (_, _) => const TicketReceiptScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // Preenche nome do paciente
      await tester.enterText(
        find.byType(TextField).at(1),
        'Luciana Pereira Silva',
      );
      await tester.pump();

      // Sala indisponível deve aparecer marcada como Indisponível e bloquear seleção
      final unavailableCard = find.byKey(
        const ValueKey<String>('room_option_Consultório 02'),
      );
      await tester.ensureVisible(unavailableCard);
      await tester.pumpAndSettle();
      expect(find.text('Indisponível'), findsOneWidget);
      await tester.tap(unavailableCard);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('está indisponível no momento'),
        findsOneWidget,
      );

      // Seleciona uma sala disponível específica (Consultório 03)
      final availableCard = find.byKey(
        const ValueKey<String>('room_option_Consultório 03'),
      );
      await tester.ensureVisible(availableCard);
      await tester.pumpAndSettle();
      await tester.tap(availableCard);
      await tester.pumpAndSettle();

      // Aguarda o SnackBar de sala indisponível fechar antes de clicar no botão no rodapé
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Emite a senha e confirma que roomId e room selecionados foram salvos
      final submitBtn = find.text('Emitir Senha na Fila');
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      if (find.text('OK').evaluate().isNotEmpty) {
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
      }

      final saved = container.read(queueProvider).latestCreatedTicket;
      expect(saved, isNotNull);
      expect(saved!.room, 'Consultório 03');
      expect(saved.roomId, 'r-03');
      expect(saved.toCreateTicketPayload()['roomId'], 'r-03');
      expect(saved.toCreateTicketPayload()['room'], 'Consultório 03');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ConsultQueueScreen filtra a fila separadamente por Unidade Básica de Saúde (UBS)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final multiUbsRepo = _MultiUbsQueueRepository();
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(MockAuthRepository()),
          queueRepositoryProvider.overrideWithValue(multiUbsRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: ConsultQueueScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Por padrão exibe "Todas as Unidades" com todos os 3 pacientes de UBS distintas
      expect(container.read(queueProvider).selectedUbs, kAllUbsOption);
      expect(container.read(queueProvider).activeFilteredTickets.length, 3);
      expect(find.text('Paciente Bacuri'), findsOneWidget);
      expect(find.text('Paciente Centro'), findsOneWidget);
      expect(find.text('Paciente Zona Rural'), findsOneWidget);
      expect(find.text('Todos (3)'), findsOneWidget);

      // Filtra só pela UBS Bacuri usando o chip rápido
      final bacuriChip = find.byKey(
        Key('ubs_chip_${normalizeUbsName('UBS Bacuri')}'),
      );
      await tester.ensureVisible(bacuriChip);
      await tester.pumpAndSettle();
      await tester.tap(bacuriChip);
      await tester.pumpAndSettle();

      expect(container.read(queueProvider).selectedUbs, 'UBS Bacuri');
      expect(container.read(queueProvider).activeFilteredTickets.length, 1);
      expect(container.read(queueProvider).filteredUbsWaitingCount, 1);
      expect(container.read(queueProvider).filteredUbsInAttendanceCount, 0);
      expect(find.text('Fila — UBS Bacuri'), findsOneWidget);
      expect(find.text('Todos (1)'), findsOneWidget);
      expect(find.text('Paciente Bacuri'), findsOneWidget);
      expect(find.text('Paciente Centro'), findsNothing);
      expect(find.text('Paciente Zona Rural'), findsNothing);

      // Filtra pela UBS Centro e confirma que NÃO mistura com "UBS Centro Novo (Zona Rural)"
      final centroChip = find.byKey(
        Key('ubs_chip_${normalizeUbsName('UBS Centro')}'),
      );
      await tester.ensureVisible(centroChip);
      await tester.pumpAndSettle();
      await tester.tap(centroChip);
      await tester.pumpAndSettle();

      expect(container.read(queueProvider).selectedUbs, 'UBS Centro');
      expect(container.read(queueProvider).activeFilteredTickets.length, 1);
      expect(container.read(queueProvider).filteredUbsWaitingCount, 0);
      expect(container.read(queueProvider).filteredUbsInAttendanceCount, 1);
      expect(find.text('Paciente Centro'), findsOneWidget);
      expect(find.text('Paciente Zona Rural'), findsNothing);
      expect(find.text('Paciente Bacuri'), findsNothing);

      // Seleciona uma UBS sem pacientes ("UBS Planalto") pelo seletor pesquisável
      await tester.ensureVisible(find.byKey(const Key('ubs_select_tap')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ubs_select_tap')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('ubs_search_input')),
        'Planalto',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('UBS Planalto'));
      await tester.pumpAndSettle();

      expect(container.read(queueProvider).activeFilteredTickets, isEmpty);
      expect(
        find.text('Nenhum paciente na fila da UBS Planalto para este filtro.'),
        findsOneWidget,
      );

      // Clica em "Ver fila de todas as unidades" para limpar o filtro
      await tester.ensureVisible(find.text('Ver fila de todas as unidades'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver fila de todas as unidades'));
      await tester.pumpAndSettle();

      expect(container.read(queueProvider).selectedUbs, kAllUbsOption);
      expect(container.read(queueProvider).activeFilteredTickets.length, 3);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Segurança e LGPD: mascara PII na tela, limpa memória no logout e bloqueia rotas sem autenticação',
    (WidgetTester tester) async {
      // 1. Valida mascaramento LGPD e sanitização de arquivo/erros
      expect(PrivacyMask.maskCpf('412.890.123-00'), '***.890.123-**');
      expect(PrivacyMask.maskSusCard('898 0012 3456 7890'), '898 **** **** 7890');
      expect(PrivacyMask.maskPhone('(99) 98412-5590'), '(99) *****-5590');
      expect(
        PrivacyMask.sanitizeFileName('../../etc/passwd'),
        'passwd',
      );
      expect(
        PrivacyMask.sanitizeErrorMessage('Invalid `prisma.ticket.findMany()`'),
        'Erro interno temporário no servidor. Tente novamente em instantes.',
      );
      expect(
        PrivacyMask.sanitizeErrorMessage('<html><body>502 Bad Gateway</body></html>'),
        'Serviço temporariamente indisponível. Tente novamente em instantes.',
      );

      // 2. Valida que PatientCallScreen oculta CPF e Cartão SUS por padrão
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(MockAuthRepository()),
          queueRepositoryProvider.overrideWithValue(MockQueueRepository()),
          historyRepositoryProvider.overrideWithValue(MockHistoryRepository()),
          statsRepositoryProvider.overrideWithValue(MockStatsRepository()),
        ],
      );
      addTearDown(container.dispose);

      await tester.runAsync(() async {
        await container.read(queueProvider.notifier).loadQueue();
        await container.read(historyProvider.notifier).loadHistory();
        await container.read(statsProvider.notifier).loadStats();
      });
      container
          .read(queueProvider.notifier)
          .selectTicketForCall(container.read(queueProvider).tickets.first);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: PatientCallScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // CPF e Cartão SUS completos NÃO devem aparecer expostos inicialmente
      expect(find.textContaining('412.890.123-00'), findsNothing);
      expect(find.textContaining('898 0012 3456 7890'), findsNothing);
      expect(find.textContaining('***.890.123-**'), findsOneWidget);
      expect(find.text('898 **** **** 7890'), findsOneWidget);

      // Botão Exibir revela apenas sob demanda do profissional
      await tester.tap(find.byKey(const Key('toggle_sensitive_data')));
      await tester.pumpAndSettle();
      expect(find.textContaining('412.890.123-00'), findsOneWidget);
      expect(find.text('898 0012 3456 7890'), findsOneWidget);

      // 3. Logout deve purgar fila, histórico e estatísticas da memória
      expect(container.read(queueProvider).tickets, isNotEmpty);
      expect(container.read(historyProvider).records, isNotEmpty);

      await tester.runAsync(() async {
        await container.read(authProvider.notifier).logout();
      });

      expect(container.read(authProvider).isAuthenticated, isFalse);
      expect(container.read(authProvider).agent.cpf, isEmpty);
      expect(container.read(queueProvider).tickets, isEmpty);
      expect(container.read(historyProvider).records, isEmpty);
      expect(container.read(statsProvider).stats.finishedCount, 0);

      // 4. Guarda de rota impede acesso a /consult-queue sem autenticação
      final router = container.read(appRouterProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      router.go('/consult-queue');
      await tester.pumpAndSettle();

      expect(find.text('Fazer Login'), findsOneWidget);
      expect(find.text('Consultar Fila'), findsNothing);
    },
  );

  testWidgets(
    'Login ADM normaliza CPF com traços (000-000-000-02) e RegisterScreen permite cadastro com conta Gmail',
    (WidgetTester tester) async {
      // 1. Normalização do CPF do ADM digitado com traços ou sem pontuação
      expect(
        RemoteAuthRepository.normalizeLoginIdentifier('000-000-000-02'),
        '000.000.000-02',
      );
      expect(
        RemoteAuthRepository.normalizeLoginIdentifier('00000000002'),
        '000.000.000-02',
      );
      expect(
        RemoteAuthRepository.normalizeLoginIdentifier('Agente.Saude@Gmail.com'),
        'agente.saude@gmail.com',
      );

      // 2. Deserialização exata do retorno real de /api/auth/login da conta ADMIN em produção
      final adminAgent = HealthAgent.fromJson(const <String, dynamic>{
        'id': 'abea7e68-0783-4dc1-b400-30f9c7b107b2',
        'name': 'Administrador UBS 02',
        'cpf': '000.000.000-02',
        'email': 'admin2@filafacil.ubs',
        'role': 'ADMIN',
        'unit': 'UBS Bacuri I',
        'phone': '',
        'registrationNumber': 'ADM-002',
      });
      expect(adminAgent.roleDisplayLabel, 'Administrador');
      expect(adminAgent.assignedUbs, 'UBS Bacuri I');
      expect(adminAgent.registration, 'ADM-002');
      expect(adminAgent.toProfileUpdateJson()['unit'], 'UBS Bacuri I');
      expect(adminAgent.toProfileUpdateJson()['registrationNumber'], 'ADM-002');

      // 3. Fluxo completo de cadastro de Agente de Saúde usando conta @gmail.com
      final mockAuthRepo = MockAuthRepository();
      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(mockAuthRepo)],
      );
      addTearDown(container.dispose);

      final router = GoRouter(
        initialLocation: '/register',
        routes: [
          GoRoute(
            path: '/register',
            builder: (_, _) => const RegisterScreen(),
          ),
          GoRoute(
            path: '/home',
            builder: (_, _) => const Scaffold(body: Text('Home Logada')),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('E-mail (Gmail ou pessoal):'), findsOneWidget);

      await tester.enterText(
        find.byType(TextField).at(0),
        'Agente Maria Silva',
      );
      await tester.enterText(find.byType(TextField).at(1), '52998224725');
      await tester.enterText(
        find.byType(TextField).at(2),
        'maria.agente.itz@gmail.com',
      );
      await tester.enterText(find.byType(TextField).at(3), '99988776655');
      await tester.enterText(find.byType(TextField).at(4), 'Senha@2026');
      await tester.enterText(find.byType(TextField).at(5), 'Senha@2026');
      await tester.pump();

      final registerBtn = find.text('Fazer cadastro');
      await tester.ensureVisible(registerBtn);
      await tester.pumpAndSettle();
      await tester.tap(registerBtn);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text('Cadastrado com sucesso!'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(container.read(authProvider).isAuthenticated, isTrue);
      expect(
        container.read(authProvider).agent.email,
        'maria.agente.itz@gmail.com',
      );
      expect(find.text('Home Logada'), findsOneWidget);
    },
  );
}

class _MultiUbsQueueRepository extends MockQueueRepository {
  static const List<QueueTicket> _multiTickets = <QueueTicket>[
    QueueTicket(
      id: 'm-01',
      positionNumber: 1,
      ticketCode: 'PRE-101',
      protocol: '#PRE-101',
      patientName: 'Paciente Centro',
      cpf: '111.111.111-11',
      birthDate: '01/01/1960',
      age: 66,
      susCard: '898 0001 0001 0001',
      specialty: 'Clínica Geral',
      room: 'Consultorio 01',
      ubsName: 'UBS Centro',
      scheduledDate: '17 Dez 2026',
      scheduledTime: '08:00',
      priorityLabel: 'Prioridade: Idoso 60+',
      priority: TicketPriority.preferencial60,
      triageNotes: 'Rotina',
      status: QueueStatus.inAttendance,
    ),
    QueueTicket(
      id: 'm-02',
      positionNumber: 2,
      ticketCode: 'NOR-102',
      protocol: '#NOR-102',
      patientName: 'Paciente Bacuri',
      cpf: '222.222.222-22',
      birthDate: '10/05/1988',
      age: 38,
      susCard: '898 0002 0002 0002',
      specialty: 'Pediatria',
      room: 'Consultorio 04',
      ubsName: 'UBS Bacuri',
      scheduledDate: '17 Dez 2026',
      scheduledTime: '09:00',
      priorityLabel: 'Atendimento Regular',
      priority: TicketPriority.normal,
      triageNotes: 'Consulta pediátrica',
      status: QueueStatus.waiting,
    ),
    QueueTicket(
      id: 'm-03',
      positionNumber: 3,
      ticketCode: 'NOR-103',
      protocol: '#NOR-103',
      patientName: 'Paciente Zona Rural',
      cpf: '333.333.333-33',
      birthDate: '20/08/1992',
      age: 34,
      susCard: '898 0003 0003 0003',
      specialty: 'Odontologia',
      room: 'Consultorio 02',
      ubsName: 'UBS Centro Novo (Zona Rural)',
      scheduledDate: '17 Dez 2026',
      scheduledTime: '10:00',
      priorityLabel: 'Atendimento Regular',
      priority: TicketPriority.normal,
      triageNotes: 'Avaliação odontológica',
      status: QueueStatus.waiting,
    ),
  ];

  @override
  Future<List<QueueTicket>> getQueueTickets({
    String? status,
    String? specialty,
    String? roomId,
    String? search,
  }) async => _multiTickets;

  @override
  Future<List<QueueTicket>> getWaitingQueue() async => _multiTickets
      .where(
        (t) => t.status == QueueStatus.waiting || t.status == QueueStatus.next,
      )
      .toList();
}

class _CustomRoomsQueueRepository extends MockQueueRepository {
  @override
  Future<List<Room>> getRooms() async => const <Room>[
    Room(
      id: 'r-01',
      name: 'Consultório 01',
      specialty: 'Clínica Geral',
      status: 'DISPONIVEL',
      currentDoctor: 'Dra. Juliana',
    ),
    Room(
      id: 'r-02',
      name: 'Consultório 02',
      specialty: 'Clínica Geral',
      status: 'OCUPADA',
      currentDoctor: 'Dr. Marcos',
    ),
    Room(
      id: 'r-03',
      name: 'Consultório 03',
      specialty: 'Ginecologia',
      status: 'DISPONIVEL',
      currentDoctor: 'Dra. Patrícia',
    ),
  ];
}
