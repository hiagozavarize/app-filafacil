import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Serviço de armazenamento seguro (Keychain no iOS / EncryptedSharedPreferences no Android)
/// para guardar tokens JWT, preferência de "Manter-se conectado" e unidade UBS ativa.
class SecureStorageService {
  SecureStorageService(FlutterSecureStorage? storage) : _storage = storage;

  /// Instância puramente em memória (ideal para testes automatizados sem canal nativo).
  factory SecureStorageService.inMemory() => SecureStorageService(null);

  final FlutterSecureStorage? _storage;

  /// Token mantido apenas em memória durante a execução atual quando o usuário
  /// desmarca a opção "Manter-se conectado".
  String? _ephemeralAccessToken;

  static const String _accessTokenKey = 'filafacil_access_token';
  static const String _refreshTokenKey = 'filafacil_refresh_token';
  static const String _rememberSessionKey = 'filafacil_remember_session';
  static const String _activeUbsKey = 'filafacil_active_ubs';
  static const String _evolutionUrlKey = 'filafacil_evolution_url';
  static const String _evolutionApiKeyKey = 'filafacil_evolution_apikey';
  static const String _evolutionInstanceKey = 'filafacil_evolution_instance';

  final Map<String, String> _memoryFallback = <String, String>{};

  Future<String?> getAccessToken() async {
    if (_ephemeralAccessToken != null && _ephemeralAccessToken!.isNotEmpty) {
      return _ephemeralAccessToken;
    }
    if (_storage == null) return _memoryFallback[_accessTokenKey];
    return _storage.read(key: _accessTokenKey);
  }

  /// Salva o token de acesso. Se [persist] for `false`, mantém o token apenas
  /// em memória para a sessão atual e remove qualquer sessão persistida em disco.
  Future<void> setAccessToken(String token, {bool persist = true}) async {
    _ephemeralAccessToken = token;
    if (_storage == null) {
      if (persist) {
        _memoryFallback[_accessTokenKey] = token;
        _memoryFallback[_rememberSessionKey] = 'true';
      } else {
        _memoryFallback.remove(_accessTokenKey);
        _memoryFallback.remove(_refreshTokenKey);
        _memoryFallback[_rememberSessionKey] = 'false';
      }
      return;
    }
    if (persist) {
      await _storage.write(key: _accessTokenKey, value: token);
      await _storage.write(key: _rememberSessionKey, value: 'true');
    } else {
      await _storage.delete(key: _accessTokenKey);
      await _storage.delete(key: _refreshTokenKey);
      await _storage.write(key: _rememberSessionKey, value: 'false');
    }
  }

  /// Indica se existe uma sessão salva em disco com "Manter-se conectado" ativo.
  Future<bool> hasPersistedSession() async {
    if (_storage == null) {
      final remember = _memoryFallback[_rememberSessionKey];
      if (remember == 'false') return false;
      final token = _memoryFallback[_accessTokenKey];
      if (token != null && token.isNotEmpty) {
        _ephemeralAccessToken = token;
        return true;
      }
      return false;
    }
    final remember = await _storage.read(key: _rememberSessionKey);
    if (remember == 'false') return false;
    final token = await _storage.read(key: _accessTokenKey);
    if (token != null && token.isNotEmpty) {
      _ephemeralAccessToken = token;
      return true;
    }
    return false;
  }

  Future<String?> getRefreshToken() async =>
      _storage == null
      ? _memoryFallback[_refreshTokenKey]
      : await _storage.read(key: _refreshTokenKey);

  Future<void> setRefreshToken(String token) async {
    _memoryFallback[_refreshTokenKey] = token;
    await _storage?.write(key: _refreshTokenKey, value: token);
  }

  Future<String?> getActiveUbs() async =>
      _storage == null
      ? _memoryFallback[_activeUbsKey]
      : await _storage.read(key: _activeUbsKey);

  Future<void> setActiveUbs(String ubsName) async {
    _memoryFallback[_activeUbsKey] = ubsName;
    await _storage?.write(key: _activeUbsKey, value: ubsName);
  }

  Future<void> clearAuthSession() async {
    _ephemeralAccessToken = null;
    _memoryFallback.remove(_accessTokenKey);
    _memoryFallback.remove(_refreshTokenKey);
    _memoryFallback.remove(_rememberSessionKey);
    await _storage?.delete(key: _accessTokenKey);
    await _storage?.delete(key: _refreshTokenKey);
    await _storage?.delete(key: _rememberSessionKey);
  }

  Future<({String? baseUrl, String? apiKey, String? instanceName})>
  getEvolutionSettings() async {
    if (_storage == null) {
      return (
        baseUrl: _memoryFallback[_evolutionUrlKey],
        apiKey: _memoryFallback[_evolutionApiKeyKey],
        instanceName: _memoryFallback[_evolutionInstanceKey],
      );
    }
    try {
      final baseUrl = await _storage.read(key: _evolutionUrlKey);
      final apiKey = await _storage.read(key: _evolutionApiKeyKey);
      final instanceName = await _storage.read(key: _evolutionInstanceKey);
      return (
        baseUrl: baseUrl ?? _memoryFallback[_evolutionUrlKey],
        apiKey: apiKey ?? _memoryFallback[_evolutionApiKeyKey],
        instanceName: instanceName ?? _memoryFallback[_evolutionInstanceKey],
      );
    } catch (_) {
      return (
        baseUrl: _memoryFallback[_evolutionUrlKey],
        apiKey: _memoryFallback[_evolutionApiKeyKey],
        instanceName: _memoryFallback[_evolutionInstanceKey],
      );
    }
  }

  Future<void> saveEvolutionSettings({
    required String baseUrl,
    required String apiKey,
    required String instanceName,
  }) async {
    _memoryFallback[_evolutionUrlKey] = baseUrl;
    _memoryFallback[_evolutionApiKeyKey] = apiKey;
    _memoryFallback[_evolutionInstanceKey] = instanceName;
    if (_storage == null) return;
    try {
      await _storage.write(key: _evolutionUrlKey, value: baseUrl);
      await _storage.write(key: _evolutionApiKeyKey, value: apiKey);
      await _storage.write(key: _evolutionInstanceKey, value: instanceName);
    } catch (_) {
      // Mantido em _memoryFallback.
    }
  }
}

final secureStorageProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService(const FlutterSecureStorage());
});
