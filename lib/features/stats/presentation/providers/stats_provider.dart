import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/services/file_export_service.dart';
import '../../../queue/presentation/providers/queue_provider.dart';
import '../../data/repositories/stats_repository.dart';
import '../../domain/entities/dashboard_stats.dart';

enum StatsPeriod {
  today('today', 'Hoje'),
  week('week', 'Últimos 7 dias'),
  month('month', 'Este mês');

  const StatsPeriod(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

class StatsState {
  const StatsState({
    this.stats = const DashboardStats(),
    this.period = StatsPeriod.today,
    this.isLoading = false,
    this.isExporting = false,
    this.errorMessage,
  });

  final DashboardStats stats;
  final StatsPeriod period;
  final bool isLoading;
  final bool isExporting;
  final String? errorMessage;

  StatsState copyWith({
    DashboardStats? stats,
    StatsPeriod? period,
    bool? isLoading,
    bool? isExporting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return StatsState(
      stats: stats ?? this.stats,
      period: period ?? this.period,
      isLoading: isLoading ?? this.isLoading,
      isExporting: isExporting ?? this.isExporting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class DownloadedReport {
  const DownloadedReport({
    required this.bytes,
    required this.result,
  });

  final Uint8List bytes;
  final ExportedFileResult result;
}

class StatsNotifier extends Notifier<StatsState> {
  @override
  StatsState build() => const StatsState();

  IStatsRepository get _repository => ref.read(statsRepositoryProvider);
  IFileExportService get _fileExporter => ref.read(fileExportServiceProvider);

  Future<void> loadStats({StatsPeriod? period}) async {
    final targetPeriod = period ?? state.period;
    state = state.copyWith(
      period: targetPeriod,
      isLoading: true,
      clearError: true,
    );
    try {
      // Sincroniza simultaneamente os indicadores de estatísticas e a fila ativa
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        _repository.getStats(period: targetPeriod.apiValue),
        ref.read(queueProvider.notifier).loadQueue(silent: true),
      ]);
      final data = results[0] as DashboardStats;
      state = state.copyWith(
        stats: data,
        isLoading: false,
        clearError: true,
      );
    } catch (e) {
      final msg = e is AppException ? e.message : e.toString();
      state = state.copyWith(isLoading: false, errorMessage: msg);
    }
  }

  /// Gera e salva o arquivo de relatório (`.pdf` ou `.csv`) retornado pela API.
  Future<DownloadedReport?> downloadReport({String format = 'pdf'}) async {
    state = state.copyWith(isExporting: true, clearError: true);
    try {
      final bytes = await _repository.exportReportBytes(
        format: format,
        period: state.period.apiValue,
      );
      if (bytes.isEmpty) {
        state = state.copyWith(
          isExporting: false,
          errorMessage: 'O servidor retornou um arquivo vazio.',
        );
        return null;
      }

      final isPdf = format.toLowerCase() == 'pdf';
      final ext = isPdf ? 'pdf' : 'csv';
      final mimeType = isPdf ? 'application/pdf' : 'text/csv';
      final timestamp = DateTime.now()
          .toIso8601String()
          .substring(0, 16)
          .replaceAll(':', '-');
      final fileName =
          'filafacil-relatorio-${state.period.apiValue}-$timestamp.$ext';

      final result = await _fileExporter.exportBytes(
        bytes: bytes,
        fileName: fileName,
        mimeType: mimeType,
      );

      state = state.copyWith(isExporting: false);
      return DownloadedReport(bytes: bytes, result: result);
    } catch (e) {
      final msg = e is AppException ? e.message : e.toString();
      state = state.copyWith(isExporting: false, errorMessage: msg);
      return null;
    }
  }

  Future<void> shareDownloadedReport(DownloadedReport report) async {
    await _fileExporter.shareFile(
      bytes: report.bytes,
      fileName: report.result.fileName,
      mimeType: report.result.mimeType,
      localFilePath: report.result.localFilePath,
      subject: 'Relatório FilaFácil UBS (${state.period.label})',
    );
  }

  /// Limpa indicadores em memória ao encerrar a sessão.
  void clearSessionData() {
    state = const StatsState();
  }
}

final statsProvider = NotifierProvider<StatsNotifier, StatsState>(
  StatsNotifier.new,
);
