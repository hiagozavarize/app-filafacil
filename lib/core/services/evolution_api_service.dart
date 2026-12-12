import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env_config.dart';

/// Estado de conexão da instância do WhatsApp na Evolution API.
enum EvolutionConnectionStatus {
  unknown,
  connected,
  connecting,
  disconnected,
  unreachable;

  bool get isConnected => this == EvolutionConnectionStatus.connected;

  String get displayLabel => switch (this) {
    EvolutionConnectionStatus.unknown => 'Não verificado',
    EvolutionConnectionStatus.connected => 'Bot Conectado',
    EvolutionConnectionStatus.connecting => 'Aguardando QR Code',
    EvolutionConnectionStatus.disconnected => 'Bot Desconectado',
    EvolutionConnectionStatus.unreachable => 'Servidor Offline',
  };
}

/// Configuração de acesso à Evolution API.
class EvolutionConfig extends Equatable {
  const EvolutionConfig({
    required this.baseUrl,
    required this.apiKey,
    required this.instanceName,
  });

  final String baseUrl;
  final String apiKey;
  final String instanceName;

  String get cleanBaseUrl {
    final trimmed = baseUrl.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  factory EvolutionConfig.defaults() {
    final envUrl = EnvConfig.evolutionApiUrl.trim();
    final defaultUrl = envUrl.isNotEmpty
        ? envUrl
        : 'https://filafacil-evolution-api.onrender.com';

    return EvolutionConfig(
      baseUrl: defaultUrl,
      apiKey: EnvConfig.evolutionApiKey,
      instanceName: EnvConfig.evolutionInstanceName,
    );
  }

  EvolutionConfig copyWith({
    String? baseUrl,
    String? apiKey,
    String? instanceName,
  }) {
    return EvolutionConfig(
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      instanceName: instanceName ?? this.instanceName,
    );
  }

  @override
  List<Object?> get props => [baseUrl, apiKey, instanceName];
}

/// Resultado da geração de QR Code / conexão de instância na Evolution API.
class EvolutionQrCodeResult {
  const EvolutionQrCodeResult({
    required this.status,
    this.qrCodeBytes,
    this.pairingCode,
    this.message,
  });

  final EvolutionConnectionStatus status;
  final Uint8List? qrCodeBytes;
  final String? pairingCode;
  final String? message;
}

/// Resultado do disparo de mensagem automática via Evolution API.
class EvolutionSendResult {
  const EvolutionSendResult({
    required this.success,
    this.messageId,
    this.errorMessage,
  });

  final bool success;
  final String? messageId;
  final String? errorMessage;
}

/// Contrato do cliente HTTP da Evolution API (v2 / v1).
abstract class IEvolutionApiService {
  Future<EvolutionConnectionStatus> checkConnectionState(
    EvolutionConfig config,
  );

  Future<EvolutionQrCodeResult> connectAndGetQrCode(EvolutionConfig config);

  Future<bool> logoutInstance(EvolutionConfig config);

  Future<EvolutionSendResult> sendTextMessage({
    required EvolutionConfig config,
    required String normalizedPhone,
    required String text,
  });
}

class DioEvolutionApiService implements IEvolutionApiService {
  DioEvolutionApiService([Dio? dio])
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              // Dimensionado para suportar cold-start (~35-45s) do plano gratuito no Render
              connectTimeout: EnvConfig.connectTimeout,
              receiveTimeout: const Duration(seconds: 50),
              sendTimeout: const Duration(seconds: 45),
              headers: const <String, String>{
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
            ),
          );

  final Dio _dio;

  Options _authOptions(EvolutionConfig config) {
    return Options(headers: <String, dynamic>{'apikey': config.apiKey.trim()});
  }

  static EvolutionConnectionStatus _mapRawState(String? rawState) {
    return switch (rawState?.toLowerCase().trim()) {
      'open' => EvolutionConnectionStatus.connected,
      'connecting' => EvolutionConnectionStatus.connecting,
      'close' || 'closed' => EvolutionConnectionStatus.disconnected,
      _ => EvolutionConnectionStatus.disconnected,
    };
  }

  static Uint8List? _decodeQrBase64(dynamic raw) {
    if (raw is! String || raw.trim().isEmpty) return null;
    final cleaned = raw.contains(',') ? raw.split(',').last.trim() : raw.trim();
    try {
      return base64Decode(cleaned);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<EvolutionConnectionStatus> checkConnectionState(
    EvolutionConfig config,
  ) async {
    if (config.cleanBaseUrl.isEmpty || config.instanceName.trim().isEmpty) {
      return EvolutionConnectionStatus.disconnected;
    }
    try {
      final encodedInstance = Uri.encodeComponent(config.instanceName.trim());
      final response = await _dio.get<dynamic>(
        '${config.cleanBaseUrl}/instance/connectionState/$encodedInstance',
        options: _authOptions(config),
      );
      final data = response.data;
      if (data is Map<String, dynamic>) {
        final instanceMap = data['instance'] as Map<String, dynamic>?;
        final rawState =
            (instanceMap?['state'] as String?) ?? (data['state'] as String?);
        return _mapRawState(rawState);
      }
      return EvolutionConnectionStatus.disconnected;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return EvolutionConnectionStatus.disconnected;
      }
      return EvolutionConnectionStatus.unreachable;
    } catch (_) {
      return EvolutionConnectionStatus.unreachable;
    }
  }

  @override
  Future<EvolutionQrCodeResult> connectAndGetQrCode(
    EvolutionConfig config,
  ) async {
    final instance = config.instanceName.trim();
    final encodedInstance = Uri.encodeComponent(instance);

    try {
      // 1. Verifica se a instância já existe e se já está conectada
      bool needsCreate = false;
      try {
        final stateResp = await _dio.get<dynamic>(
          '${config.cleanBaseUrl}/instance/connectionState/$encodedInstance',
          options: _authOptions(config),
        );
        final stateData = stateResp.data;
        if (stateData is Map<String, dynamic>) {
          final instanceMap = stateData['instance'] as Map<String, dynamic>?;
          final rawState =
              (instanceMap?['state'] as String?) ??
              (stateData['state'] as String?);
          if (_mapRawState(rawState).isConnected) {
            return const EvolutionQrCodeResult(
              status: EvolutionConnectionStatus.connected,
              message: 'WhatsApp já está conectado nesta instância!',
            );
          }
        }
      } on DioException catch (e) {
        if (e.response?.statusCode == 404) {
          needsCreate = true;
        } else {
          rethrow;
        }
      }

      // 2. Cria a instância automaticamente caso ainda não exista no servidor
      if (needsCreate) {
        final createResp = await _dio.post<dynamic>(
          '${config.cleanBaseUrl}/instance/create',
          data: <String, dynamic>{
            'instanceName': instance,
            'qrcode': true,
            'integration': 'WHATSAPP-BAILEYS',
          },
          options: _authOptions(config),
        );
        final createData = createResp.data;
        if (createData is Map<String, dynamic>) {
          final qrMap = createData['qrcode'] as Map<String, dynamic>?;
          final qrBytes = _decodeQrBase64(
            qrMap?['base64'] ?? createData['base64'],
          );
          final pairingCode =
              (qrMap?['pairingCode'] as String?) ??
              (createData['pairingCode'] as String?);
          if (qrBytes != null) {
            return EvolutionQrCodeResult(
              status: EvolutionConnectionStatus.connecting,
              qrCodeBytes: qrBytes,
              pairingCode: pairingCode,
              message: 'Escaneie o QR Code com o WhatsApp da UBS.',
            );
          }
        }
      }

      // 3. Solicita o QR Code de conexão da instância existente
      final connectResp = await _dio.get<dynamic>(
        '${config.cleanBaseUrl}/instance/connect/$encodedInstance',
        options: _authOptions(config),
      );
      final connectData = connectResp.data;
      if (connectData is Map<String, dynamic>) {
        final instanceMap = connectData['instance'] as Map<String, dynamic>?;
        final rawState =
            (instanceMap?['state'] as String?) ??
            (connectData['state'] as String?);
        if (_mapRawState(rawState).isConnected) {
          return const EvolutionQrCodeResult(
            status: EvolutionConnectionStatus.connected,
            message: 'WhatsApp conectado com sucesso!',
          );
        }

        final qrMap = connectData['qrcode'] as Map<String, dynamic>?;
        final qrBytes = _decodeQrBase64(
          connectData['base64'] ?? qrMap?['base64'],
        );
        final pairingCode =
            (connectData['pairingCode'] as String?) ??
            (qrMap?['pairingCode'] as String?);

        return EvolutionQrCodeResult(
          status: EvolutionConnectionStatus.connecting,
          qrCodeBytes: qrBytes,
          pairingCode: pairingCode,
          message: qrBytes != null
              ? 'Escaneie o QR Code abaixo no WhatsApp.'
              : 'Instância iniciada. Aguarde alguns segundos e atualize o QR Code.',
        );
      }

      return const EvolutionQrCodeResult(
        status: EvolutionConnectionStatus.disconnected,
        message: 'Resposta inesperada da Evolution API.',
      );
    } on DioException catch (e) {
      return EvolutionQrCodeResult(
        status: EvolutionConnectionStatus.unreachable,
        message: _friendlyDioError(e, config),
      );
    } catch (e) {
      return EvolutionQrCodeResult(
        status: EvolutionConnectionStatus.unreachable,
        message: 'Erro ao gerar QR Code: $e',
      );
    }
  }

  @override
  Future<bool> logoutInstance(EvolutionConfig config) async {
    try {
      final encodedInstance = Uri.encodeComponent(config.instanceName.trim());
      await _dio.delete<dynamic>(
        '${config.cleanBaseUrl}/instance/logout/$encodedInstance',
        options: _authOptions(config),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<EvolutionSendResult> sendTextMessage({
    required EvolutionConfig config,
    required String normalizedPhone,
    required String text,
  }) async {
    final encodedInstance = Uri.encodeComponent(config.instanceName.trim());
    final endpoint = '${config.cleanBaseUrl}/message/sendText/$encodedInstance';

    try {
      final response = await _dio.post<dynamic>(
        endpoint,
        data: <String, dynamic>{
          'number': normalizedPhone,
          'text': text,
          'delay': 800,
          'linkPreview': false,
        },
        options: _authOptions(config),
      );
      return _parseSendResponse(response.data);
    } on DioException catch (e) {
      final rawBody = e.response?.data?.toString() ?? '';
      // Fallback automático para servidores Evolution API v1.x
      if (e.response?.statusCode == 400 && rawBody.contains('textMessage')) {
        try {
          final v1Response = await _dio.post<dynamic>(
            endpoint,
            data: <String, dynamic>{
              'number': normalizedPhone,
              'options': <String, dynamic>{
                'delay': 800,
                'presence': 'composing',
              },
              'textMessage': <String, dynamic>{'text': text},
            },
            options: _authOptions(config),
          );
          return _parseSendResponse(v1Response.data);
        } on DioException catch (retryErr) {
          return EvolutionSendResult(
            success: false,
            errorMessage: _friendlyDioError(retryErr, config),
          );
        }
      }

      return EvolutionSendResult(
        success: false,
        errorMessage: _friendlyDioError(e, config),
      );
    } catch (e) {
      return EvolutionSendResult(
        success: false,
        errorMessage: 'Falha inesperada ao enviar pelo Bot: $e',
      );
    }
  }

  EvolutionSendResult _parseSendResponse(dynamic data) {
    if (data is Map<String, dynamic>) {
      final keyMap = data['key'] as Map<String, dynamic>?;
      final messageId =
          (keyMap?['id'] as String?) ?? (data['messageId'] as String?);
      return EvolutionSendResult(success: true, messageId: messageId);
    }
    return const EvolutionSendResult(success: true);
  }

  String _friendlyDioError(DioException e, EvolutionConfig config) {
    final statusCode = e.response?.statusCode;
    final bodyText = e.response?.data?.toString() ?? '';

    if (statusCode == 401 || statusCode == 403) {
      return 'API Key inválida na Evolution API. Confira a chave nas configurações do Bot.';
    }
    if (statusCode == 404) {
      return 'Instância "${config.instanceName}" não encontrada. Abra a tela do Bot e gere o QR Code.';
    }
    if (statusCode == 400) {
      if (bodyText.toLowerCase().contains('exists') &&
          bodyText.toLowerCase().contains('false')) {
        return 'Este telefone não possui conta ativa no WhatsApp.';
      }
      if (bodyText.toLowerCase().contains('connection') ||
          bodyText.toLowerCase().contains('closed')) {
        return 'O Bot WhatsApp está desconectado. Escaneie o QR Code na tela do Bot.';
      }
      return 'Não foi possível enviar a mensagem (verifique se o Bot está conectado via QR Code).';
    }
    if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return 'Servidor Evolution API em nuvem inacessível (${config.cleanBaseUrl}). Se acabou de publicar no Render ou o servidor estava hibernando, aguarde ~30s e tente novamente.';
    }
    return 'Erro na Evolution API (${statusCode ?? e.type.name}). Verifique a conexão do Bot.';
  }
}

final evolutionApiServiceProvider = Provider<IEvolutionApiService>(
  (ref) => DioEvolutionApiService(),
);
