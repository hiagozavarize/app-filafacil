import 'package:flutter/foundation.dart';

/// Configuração central de ambiente para conexão com a API REST do FilaFácil UBS.
///
/// Por padrão o aplicativo se conecta à API em produção no Render:
/// `https://backend-filafacil.onrender.com`
///
/// Para usar o modo offline (dados mockados) durante desenvolvimento:
/// `flutter run --dart-define=USE_MOCK_BACKEND=true`
///
/// Para apontar para um servidor local (somente em modo debug):
/// `flutter run --dart-define=API_BASE_URL=http://localhost:3001`
final class EnvConfig {
  const EnvConfig._();

  /// Define se o aplicativo utiliza os repositórios Mock em memória
  /// ou os repositórios remotos conectados à API REST em produção.
  static const bool useMockBackend = bool.fromEnvironment(
    'USE_MOCK_BACKEND',
    defaultValue: false,
  );

  /// URL base da API REST do FilaFácil UBS (sem barra final).
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://backend-filafacil.onrender.com',
  );

  /// URL para WebSocket (atualização em tempo real do painel da UBS).
  static const String wsBaseUrl = String.fromEnvironment(
    'WS_BASE_URL',
    defaultValue: 'wss://backend-filafacil.onrender.com',
  );

  /// Valida que builds de produção (release) utilizam exclusivamente HTTPS,
  /// impedindo tráfego de credenciais e dados de saúde em texto plano.
  static String get validatedApiBaseUrl {
    final uri = Uri.tryParse(apiBaseUrl.trim());
    if (kReleaseMode && (uri == null || uri.scheme != 'https')) {
      throw StateError(
        'Configuração insegura: API_BASE_URL deve usar HTTPS em produção.',
      );
    }
    return apiBaseUrl;
  }

  /// Timeout de conexão HTTP (dimensionado para suportar cold-start no Render Free).
  static const Duration connectTimeout = Duration(seconds: 65);

  /// Timeout de leitura HTTP (dimensionado para suportar cold-start no Render Free).
  static const Duration receiveTimeout = Duration(seconds: 65);

  /// Versão exibida no app.
  static const String appVersionLabel = 'SUS Digital • Versão 1.0';
}
