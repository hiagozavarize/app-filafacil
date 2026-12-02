import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/env_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../domain/entities/dashboard_stats.dart';

abstract interface class IStatsRepository {
  Future<DashboardStats> getStats({String period = 'today'});

  Future<Uint8List> exportReportBytes({
    String format = 'pdf',
    String period = 'today',
  });
}

/// Implementação remota conectada a `/api/stats/dashboard`, `/api/stats/reports` e `/api/stats/export`.
class RemoteStatsRepository implements IStatsRepository {
  const RemoteStatsRepository(this._apiClient);

  final ApiClient _apiClient;

  @override
  Future<DashboardStats> getStats({String period = 'today'}) async {
    final results = await Future.wait<Map<String, dynamic>?>(<Future<Map<String, dynamic>?>>[
      _apiClient.get(ApiEndpoints.statsDashboard),
      _apiClient
          .get(
            ApiEndpoints.statsReports,
            queryParameters: <String, dynamic>{'period': period},
          )
          .then<Map<String, dynamic>?>((value) => value)
          .catchError((_) => null),
    ]);

    final dashboardJson = results[0] ?? const <String, dynamic>{};
    final reportJson = results[1];

    return DashboardStats.fromApi(
      dashboardJson: dashboardJson,
      reportJson: reportJson,
    );
  }

  @override
  Future<Uint8List> exportReportBytes({
    String format = 'pdf',
    String period = 'today',
  }) async {
    return _apiClient.getBytes(
      ApiEndpoints.statsExport,
      queryParameters: <String, dynamic>{
        'format': format,
        'period': period,
      },
    );
  }
}

class MockStatsRepository implements IStatsRepository {
  @override
  Future<DashboardStats> getStats({String period = 'today'}) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return DashboardStats.mockDefault;
  }

  @override
  Future<Uint8List> exportReportBytes({
    String format = 'pdf',
    String period = 'today',
  }) async {
    if (format == 'pdf') {
      return Uint8List.fromList(
        utf8.encode(
          '%PDF-1.4\n% FilaFacil UBS Mock Report ($period)\n%%EOF\n',
        ),
      );
    }
    return Uint8List.fromList(
      utf8.encode(
        '\uFEFF"Especialidade";"Qtd. Atendimentos";"Percentual (%)"\r\n"Clínico Geral";"18";"100%"',
      ),
    );
  }
}

final statsRepositoryProvider = Provider<IStatsRepository>((ref) {
  if (EnvConfig.useMockBackend) {
    return MockStatsRepository();
  }
  return RemoteStatsRepository(ref.watch(apiClientProvider));
});
