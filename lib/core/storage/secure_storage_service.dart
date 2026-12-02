import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Serviço de armazenamento seguro (Keychain no iOS / EncryptedSharedPreferences no Android)
/// para guardar tokens JWT, preferência de "Manter-se conectado" e unidade UBS ativa.
class SecureStorageService {
  SecureStorageService(this._storage);

  final FlutterSecureStorage _storage;

  /// Token mantido apenas em memória durante a execução atual quando o usuário
  /// desmarca a opção "Manter-se conectado".
  String? _ephemeralAccessToken;

  static const String _accessTokenKey = 'filafacil_access_token';
  static const String _refreshTokenKey = 'filafacil_refresh_token';
  static const String _rememberSessionKey = 'filafacil_remember_session';
  static const String _activeUbsKey = 'filafacil_active_ubs';

  Future<String?> getAccessToken() async {
    if (_ephemeralAccessToken != null && _ephemeralAccessToken!.isNotEmpty) {
      return _ephemeralAccessToken;
    }
    return _storage.read(key: _accessTokenKey);
  }

  /// Salva o token de acesso. Se [persist] for `false`, mantém o token apenas
  /// em memória para a sessão atual e remove qualquer sessão persistida em disco.
  Future<void> setAccessToken(String token, {bool persist = true}) async {
    _ephemeralAccessToken = token;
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
    final remember = await _storage.read(key: _rememberSessionKey);
    if (remember == 'false') return false;
    final token = await _storage.read(key: _accessTokenKey);
    if (token != null && token.isNotEmpty) {
      _ephemeralAccessToken = token;
      return true;
    }
    return false;
  }

  Future<String?> getRefreshToken() => _storage.read(key: _refreshTokenKey);

  Future<void> setRefreshToken(String token) =>
      _storage.write(key: _refreshTokenKey, value: token);

  Future<String?> getActiveUbs() => _storage.read(key: _activeUbsKey);

  Future<void> setActiveUbs(String ubsName) =>
      _storage.write(key: _activeUbsKey, value: ubsName);

  Future<void> clearAuthSession() async {
    _ephemeralAccessToken = null;
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
    await _storage.delete(key: _rememberSessionKey);
  }
}

final secureStorageProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService(const FlutterSecureStorage());
});
