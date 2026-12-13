import 'dart:convert';
import 'dart:typed_data';

import 'package:filafacil_ubs/core/services/evolution_api_service.dart';
import 'package:filafacil_ubs/core/services/file_export_service.dart';
import 'package:filafacil_ubs/core/services/whatsapp_service.dart';
import 'package:filafacil_ubs/core/storage/secure_storage_service.dart';
import 'package:filafacil_ubs/core/utils/input_formatters.dart';
import 'package:filafacil_ubs/core/widgets/ubs_select_field.dart';
import 'package:filafacil_ubs/features/auth/data/repositories/auth_repository.dart';
import 'package:filafacil_ubs/features/auth/domain/entities/health_agent.dart';
import 'package:filafacil_ubs/features/auth/presentation/providers/auth_provider.dart';
import 'package:filafacil_ubs/features/auth/presentation/screens/login_screen.dart';
import 'package:filafacil_ubs/features/history/data/repositories/history_repository.dart';
import 'package:filafacil_ubs/features/history/presentation/providers/history_provider.dart';
import 'package:filafacil_ubs/features/home/presentation/screens/home_screen.dart';
import 'package:filafacil_ubs/features/queue/data/repositories/queue_repository.dart';
import 'package:filafacil_ubs/features/queue/domain/entities/queue_ticket.dart';
import 'package:filafacil_ubs/features/queue/presentation/providers/queue_provider.dart';
import 'package:filafacil_ubs/features/queue/presentation/screens/add_to_queue_screen.dart';
import 'package:filafacil_ubs/features/queue/presentation/screens/consult_queue_screen.dart';
import 'package:filafacil_ubs/features/queue/presentation/screens/patient_call_screen.dart';
import 'package:filafacil_ubs/features/queue/presentation/screens/ticket_receipt_screen.dart';
import 'package:filafacil_ubs/features/stats/data/repositories/stats_repository.dart';
import 'package:filafacil_ubs/features/stats/domain/entities/dashboard_stats.dart';
import 'package:filafacil_ubs/features/stats/presentation/providers/stats_provider.dart';
import 'package:filafacil_ubs/features/stats/presentation/screens/stats_screen.dart';
import 'package:filafacil_ubs/features/whatsapp_bot/presentation/screens/whatsapp_bot_screen.dart';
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

class _FakeEvolutionApiService implements IEvolutionApiService {
  EvolutionConnectionStatus connectionStatus =
      EvolutionConnectionStatus.connected;
  EvolutionConfig? lastConfig;
  String? lastPhone;
  String? lastText;

  static final Uint8List _samplePng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  );

  @override
  Future<EvolutionConnectionStatus> checkConnectionState(
    EvolutionConfig config,
  ) async {
    lastConfig = config;
    return connectionStatus;
  }

  @override
  Future<EvolutionQrCodeResult> connectAndGetQrCode(
    EvolutionConfig config,
  ) async {
    lastConfig = config;
    connectionStatus = EvolutionConnectionStatus.connecting;
    return EvolutionQrCodeResult(
      status: EvolutionConnectionStatus.connecting,
      qrCodeBytes: _samplePng,
      pairingCode: 'UBS-1234',
      message: 'Escaneie o QR Code com o WhatsApp da UBS.',
    );
  }

  @override
  Future<bool> logoutInstance(EvolutionConfig config) async {
    connectionStatus = EvolutionConnectionStatus.disconnected;
    return true;
  }

  @override
  Future<EvolutionSendResult> sendTextMessage({
    required EvolutionConfig config,
    required String normalizedPhone,
    required String text,
  }) async {
    lastConfig = config;
    lastPhone = normalizedPhone;
    lastText = text;
    return const EvolutionSendResult(success: true, messageId: 'evo-msg-001');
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
        find.text('UBS Cafeteira (Maria das Graças Viana)'),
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

      final fakeEvolution = _FakeEvolutionApiService();
      final fakeWhatsApp = _FakeWhatsAppService();
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(MockAuthRepository()),
          queueRepositoryProvider.overrideWithValue(MockQueueRepository()),
          secureStorageProvider.overrideWithValue(
            SecureStorageService.inMemory(),
          ),
          evolutionApiServiceProvider.overrideWithValue(fakeEvolution),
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

      // Antes de clicar no botão, nenhuma mensagem deve ter sido disparada
      expect(fakeEvolution.lastPhone, isNull);

      // Clica em Enviar Senha pelo WhatsApp (disparo automático via Bot Evolution API)
      final sendButtonFinder = find.byKey(const Key('send_whatsapp_button'));
      await tester.ensureVisible(sendButtonFinder);
      await tester.pumpAndSettle();
      await tester.tap(sendButtonFinder);
      await tester.pumpAndSettle();

      expect(fakeEvolution.lastPhone, '5599984125590');
      expect(
        fakeEvolution.lastText,
        contains('Seu agendamento na fila pelo *FilaFácil UBS* está confirmado!'),
      );
      expect(
        find.text('Confirmação enviada automaticamente pelo Bot WhatsApp!'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'WhatsAppBotScreen permite configurar Evolution API, gerar QR Code e enviar mensagem de teste',
    (WidgetTester tester) async {
      final fakeEvolution = _FakeEvolutionApiService()
        ..connectionStatus = EvolutionConnectionStatus.disconnected;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(MockAuthRepository()),
            secureStorageProvider.overrideWithValue(
              SecureStorageService.inMemory(),
            ),
            evolutionApiServiceProvider.overrideWithValue(fakeEvolution),
          ],
          child: const MaterialApp(home: WhatsAppBotScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bot WhatsApp (Evolution API)'), findsOneWidget);

      // Gera o QR Code de pareamento da instância
      final qrBtn = find.byKey(const Key('generate_qr_button'));
      await tester.ensureVisible(qrBtn);
      await tester.pumpAndSettle();
      await tester.tap(qrBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('evolution_qr_image')), findsOneWidget);
      expect(find.textContaining('UBS-1234'), findsOneWidget);

      // Envia uma mensagem de teste pelo Bot
      final testPhoneInput = find.descendant(
        of: find.byKey(const Key('bot_test_phone_field')),
        matching: find.byType(TextField),
      );
      await tester.ensureVisible(testPhoneInput);
      await tester.pumpAndSettle();
      await tester.enterText(testPhoneInput, '99988112233');
      await tester.pump();

      final sendTestBtn = find.byKey(const Key('send_test_bot_button'));
      await tester.ensureVisible(sendTestBtn);
      await tester.pumpAndSettle();
      await tester.tap(sendTestBtn);
      await tester.pumpAndSettle();

      expect(fakeEvolution.lastPhone, '5599988112233');
      expect(fakeEvolution.lastText, contains('Teste de Bot'));
      expect(
        find.text('Mensagem de teste enviada com sucesso pelo Bot!'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Agendamento preserva exatamente a data e o horário escolhidos sem deslocamento de fuso UTC',
    (WidgetTester tester) async {
      // 1. Garante que o scheduledAt retornado pelo backend em UTC (ex: 07:00Z do dia 29)
      // não sofra deslocamento de -3h/-8h nem mude para o dia anterior.
      final apiTicket = QueueTicket.fromJson(const <String, dynamic>{
        'id': 'sched-utc-01',
        'code': 'NOR-015',
        'patientName': 'Francisca Alves',
        'priority': 'NORMAL',
        'status': 'AGUARDANDO',
        'serviceLabel': 'Clínica Geral',
        'scheduledAt': '2026-12-29T07:00:00.000Z',
        'createdAt': '2026-12-12T23:55:00.000Z',
      });
      expect(apiTicket.scheduledDate, '29 Dez 2026');
      expect(apiTicket.scheduledDateIso, '2026-12-29');
      expect(apiTicket.scheduledTime, '07:00');

      final payload = apiTicket.toCreateTicketPayload();
      expect(payload['scheduledDate'], '2026-12-29');
      expect(payload['selectedDate'], '2026-12-29');
      expect(payload['scheduledTime'], '07:00');
      expect(payload['selectedTime'], '07:00');

      // 2. Testa fluxo completo na tela AddToQueueScreen selecionando outro mês, último dia e horário 14:30
      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(MockAuthRepository()),
          queueRepositoryProvider.overrideWithValue(MockQueueRepository()),
          secureStorageProvider.overrideWithValue(
            SecureStorageService.inMemory(),
          ),
          evolutionApiServiceProvider.overrideWithValue(
            _FakeEvolutionApiService(),
          ),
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
}
