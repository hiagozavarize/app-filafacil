import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';

import '../config/env_config.dart';
import '../errors/app_exception.dart';
import '../storage/secure_storage_service.dart';
import '../utils/privacy_mask.dart';

/// Cliente HTTP centralizado (Dio) configurado com autenticação Bearer JWT,
/// logs seguros (desabilitados em produção e sem parâmetros sensíveis) e
/// tratamento padronizado de respostas e erros da API FilaFácil UBS.
class ApiClient {
  ApiClient({
    required Dio dio,
    required SecureStorageService secureStorage,
    Logger? logger,
  }) : _logger =
           logger ??
           Logger(
             level: kDebugMode ? Level.debug : Level.off,
             printer: PrettyPrinter(methodCount: 0),
           ) {
    _dio = dio;
    _secureStorage = secureStorage;
    _configureInterceptors();
  }

  late final Dio _dio;
  late final SecureStorageService _secureStorage;
  final Logger _logger;

  void _configureInterceptors() {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _secureStorage.getAccessToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          options.headers['Accept'] =
              (options.responseType == ResponseType.plain ||
                  options.responseType == ResponseType.bytes)
              ? '*/*'
              : 'application/json';
          if (options.data != null) {
            options.headers['Content-Type'] = 'application/json';
          }
          if (kDebugMode) {
            // Registra apenas o método e o caminho (nunca query params, headers ou body).
            _logger.d('[API REQ] ${options.method} ${options.path}');
          }
          handler.next(options);
        },
        onResponse: (response, handler) {
          if (kDebugMode) {
            _logger.d(
              '[API RES] ${response.statusCode} ${response.requestOptions.path}',
            );
          }
          handler.next(response);
        },
        onError: (error, handler) async {
          if (kDebugMode) {
            _logger.e(
              '[API ERR] ${error.response?.statusCode ?? error.type.name} ${error.requestOptions.path}',
            );
          }
          if (error.response?.statusCode == 401 &&
              !error.requestOptions.path.contains('/auth/login')) {
            await _secureStorage.clearAuthSession();
          }
          handler.next(error);
        },
      ),
    );
  }

  Future<T> _withColdStartRetry<T>(Future<T> Function() requestFn) async {
    try {
      return await requestFn();
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      final isTransient =
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.connectionError ||
          code == 502 ||
          code == 503 ||
          code == 504;
      if (!isTransient) rethrow;
      await Future<void>.delayed(const Duration(seconds: 2));
      return await requestFn();
    }
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _withColdStartRetry(
        () => _dio.get<dynamic>(
          path,
          queryParameters: _cleanQuery(queryParameters),
        ),
      );
      return _asMap(response.data);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Future<Map<String, dynamic>?> getNullable(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: _cleanQuery(queryParameters),
      );
      if (response.data == null) return null;
      if (response.data is Map<String, dynamic>) {
        final map = response.data as Map<String, dynamic>;
        return map.isEmpty ? null : map;
      }
      return null;
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Future<List<dynamic>> getList(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: _cleanQuery(queryParameters),
      );
      return _asList(response.data);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Future<String> getText(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.get<String>(
        path,
        queryParameters: _cleanQuery(queryParameters),
        options: Options(responseType: ResponseType.plain),
      );
      return response.data ?? '';
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Future<Uint8List> getBytes(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.get<List<int>>(
        path,
        queryParameters: _cleanQuery(queryParameters),
        options: Options(responseType: ResponseType.bytes),
      );
      final raw = response.data;
      if (raw == null) return Uint8List(0);
      return Uint8List.fromList(raw);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? data,
  }) async {
    try {
      final response = await _withColdStartRetry(
        () => _dio.post<dynamic>(path, data: data),
      );
      return _asMap(response.data);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? data,
  }) async {
    try {
      final response = await _dio.put<dynamic>(path, data: data);
      return _asMap(response.data);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? data,
  }) async {
    try {
      final response = await _dio.patch<dynamic>(path, data: data);
      return _asMap(response.data);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Future<void> delete(String path) async {
    try {
      await _dio.delete<void>(path);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Map<String, dynamic>? _cleanQuery(Map<String, dynamic>? params) {
    if (params == null) return null;
    final cleaned = <String, dynamic>{};
    for (final entry in params.entries) {
      final v = entry.value;
      if (v != null && (v is! String || v.trim().isNotEmpty)) {
        cleaned[entry.key] = v;
      }
    }
    return cleaned.isEmpty ? null : cleaned;
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return <String, dynamic>{};
  }

  List<dynamic> _asList(dynamic data) {
    if (data is List<dynamic>) return data;
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      const candidateKeys = <String>[
        'data',
        'items',
        'tickets',
        'patients',
        'rooms',
        'history',
        'records',
        'results',
      ];
      for (final key in candidateKeys) {
        final value = map[key];
        if (value is List<dynamic>) return value;
      }
    }
    return <dynamic>[];
  }

  AppException _mapDioException(DioException error) {
    final statusCode = error.response?.statusCode;
    final data = error.response?.data;
    String? serverMessage;
    if (data is Map<String, dynamic>) {
      final details = data['details'];
      String? detailMessage;
      if (details is List && details.isNotEmpty) {
        final first = details.first;
        if (first is Map && first['message'] is String) {
          detailMessage = (first['message'] as String).trim();
        }
      }
      serverMessage =
          (detailMessage != null && detailMessage.isNotEmpty)
          ? detailMessage
          : (data['error'] as String? ?? data['message'] as String?);
    } else if (data is String && data.trim().isNotEmpty) {
      serverMessage = data.trim();
    }

    // Sanitiza mensagens técnicas (Prisma/SQL/HTML/tokens) antes de exibir ao usuário.
    serverMessage = PrivacyMask.sanitizeErrorMessage(serverMessage);

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.connectionError) {
      return const NetworkException(
        message:
            'Não foi possível conectar à API FilaFácil UBS. Verifique sua internet ou tente novamente em instantes.',
      );
    }

    return switch (statusCode) {
      401 => UnauthorizedException(
        message: serverMessage ?? 'Sessão expirada ou credenciais inválidas.',
      ),
      404 => NotFoundException(
        message: serverMessage ?? 'Recurso não encontrado.',
      ),
      400 || 409 || 422 => ValidationException(
        message: serverMessage ?? 'Dados inválidos enviados na requisição.',
      ),
      _ => ServerException(
        message: serverMessage ?? 'Erro inesperado na comunicação com a API.',
        statusCode: statusCode,
      ),
    };
  }
}

final dioProvider = Provider<Dio>((ref) {
  return Dio(
    BaseOptions(
      baseUrl: EnvConfig.validatedApiBaseUrl,
      connectTimeout: EnvConfig.connectTimeout,
      receiveTimeout: EnvConfig.receiveTimeout,
    ),
  );
});

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    dio: ref.watch(dioProvider),
    secureStorage: ref.watch(secureStorageProvider),
  );
});
