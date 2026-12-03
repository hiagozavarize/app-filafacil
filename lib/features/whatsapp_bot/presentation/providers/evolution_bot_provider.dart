import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/evolution_api_service.dart';
import '../../../../core/storage/secure_storage_service.dart';

class EvolutionBotState {
  const EvolutionBotState({
    required this.config,
    this.status = EvolutionConnectionStatus.unknown,
    this.qrCodeBytes,
    this.pairingCode,
    this.statusMessage,
    this.errorMessage,
    this.isLoading = false,
    this.isSending = false,
  });

  final EvolutionConfig config;
  final EvolutionConnectionStatus status;
  final Uint8List? qrCodeBytes;
  final String? pairingCode;
  final String? statusMessage;
  final String? errorMessage;
  final bool isLoading;
  final bool isSending;

  EvolutionBotState copyWith({
    EvolutionConfig? config,
    EvolutionConnectionStatus? status,
    Uint8List? qrCodeBytes,
    bool clearQrCode = false,
    String? pairingCode,
    String? statusMessage,
    String? errorMessage,
    bool clearError = false,
    bool? isLoading,
    bool? isSending,
  }) {
    return EvolutionBotState(
      config: config ?? this.config,
      status: status ?? this.status,
      qrCodeBytes: clearQrCode ? null : (qrCodeBytes ?? this.qrCodeBytes),
      pairingCode: clearQrCode ? null : (pairingCode ?? this.pairingCode),
      statusMessage: statusMessage ?? this.statusMessage,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isLoading: isLoading ?? this.isLoading,
      isSending: isSending ?? this.isSending,
    );
  }
}

class EvolutionBotNotifier extends Notifier<EvolutionBotState> {
  late IEvolutionApiService _service;
  late SecureStorageService _storage;

  @override
  EvolutionBotState build() {
    _service = ref.watch(evolutionApiServiceProvider);
    _storage = ref.watch(secureStorageProvider);
    return EvolutionBotState(config: EvolutionConfig.defaults());
  }

  /// Carrega configurações salvas e consulta o status atual da instância na Evolution API.
  Future<void> initializeAndCheckStatus() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final saved = await _storage.getEvolutionSettings();
    final defaults = EvolutionConfig.defaults();
    final mergedConfig = EvolutionConfig(
      baseUrl: (saved.baseUrl != null && saved.baseUrl!.trim().isNotEmpty)
          ? saved.baseUrl!.trim()
          : defaults.baseUrl,
      apiKey: (saved.apiKey != null && saved.apiKey!.trim().isNotEmpty)
          ? saved.apiKey!.trim()
          : defaults.apiKey,
      instanceName:
          (saved.instanceName != null && saved.instanceName!.trim().isNotEmpty)
          ? saved.instanceName!.trim()
          : defaults.instanceName,
    );

    final connStatus = await _service.checkConnectionState(mergedConfig);
    state = state.copyWith(
      config: mergedConfig,
      status: connStatus,
      clearQrCode: connStatus.isConnected,
      isLoading: false,
      statusMessage: connStatus.isConnected
          ? 'Bot pronto para disparar confirmações no WhatsApp!'
          : null,
    );
  }

  /// Salva novas credenciais/URL da Evolution API e testa a conexão imediatamente.
  Future<EvolutionConnectionStatus> saveConfig({
    required String baseUrl,
    required String apiKey,
    required String instanceName,
  }) async {
    final updated = EvolutionConfig(
      baseUrl: baseUrl.trim(),
      apiKey: apiKey.trim(),
      instanceName: instanceName.trim(),
    );
    state = state.copyWith(
      config: updated,
      isLoading: true,
      clearError: true,
      clearQrCode: true,
    );
    await _storage.saveEvolutionSettings(
      baseUrl: updated.cleanBaseUrl,
      apiKey: updated.apiKey,
      instanceName: updated.instanceName,
    );
    final connStatus = await _service.checkConnectionState(updated);
    state = state.copyWith(
      status: connStatus,
      isLoading: false,
      statusMessage: 'Configurações salvas (${connStatus.displayLabel}).',
    );
    return connStatus;
  }

  /// Cria a instância (se necessário) e busca o QR Code de pareamento do WhatsApp.
  Future<EvolutionQrCodeResult> generateQrCode() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final result = await _service.connectAndGetQrCode(state.config);
    if (result.status == EvolutionConnectionStatus.unreachable) {
      state = state.copyWith(
        status: result.status,
        isLoading: false,
        errorMessage: result.message,
      );
    } else {
      state = state.copyWith(
        status: result.status,
        qrCodeBytes: result.qrCodeBytes,
        clearQrCode: result.status.isConnected,
        pairingCode: result.pairingCode,
        statusMessage: result.message,
        isLoading: false,
        clearError: true,
      );
    }
    return result;
  }

  /// Desconecta o WhatsApp da instância atual na Evolution API.
  Future<bool> disconnectBot() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final ok = await _service.logoutInstance(state.config);
    state = state.copyWith(
      status: ok ? EvolutionConnectionStatus.disconnected : state.status,
      clearQrCode: true,
      isLoading: false,
      statusMessage: ok ? 'Instância desconectada com sucesso.' : null,
      errorMessage: ok ? null : 'Não foi possível desconectar a instância.',
    );
    return ok;
  }

  /// Dispara automaticamente a mensagem de confirmação pelo Bot via Evolution API.
  Future<EvolutionSendResult> sendConfirmation({
    required String normalizedPhone,
    required String message,
  }) async {
    state = state.copyWith(isSending: true, clearError: true);
    // Garante que as configurações salvas em disco foram carregadas
    final saved = await _storage.getEvolutionSettings();
    final activeConfig = state.config.copyWith(
      baseUrl: (saved.baseUrl != null && saved.baseUrl!.trim().isNotEmpty)
          ? saved.baseUrl!.trim()
          : state.config.baseUrl,
      apiKey: (saved.apiKey != null && saved.apiKey!.trim().isNotEmpty)
          ? saved.apiKey!.trim()
          : state.config.apiKey,
      instanceName:
          (saved.instanceName != null && saved.instanceName!.trim().isNotEmpty)
          ? saved.instanceName!.trim()
          : state.config.instanceName,
    );

    final result = await _service.sendTextMessage(
      config: activeConfig,
      normalizedPhone: normalizedPhone,
      text: message,
    );

    state = state.copyWith(
      config: activeConfig,
      status: result.success
          ? EvolutionConnectionStatus.connected
          : state.status,
      isSending: false,
      errorMessage: result.success ? null : result.errorMessage,
    );
    return result;
  }
}

final evolutionBotProvider =
    NotifierProvider<EvolutionBotNotifier, EvolutionBotState>(
      EvolutionBotNotifier.new,
    );
