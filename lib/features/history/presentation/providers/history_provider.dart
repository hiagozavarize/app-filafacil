import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/services/file_export_service.dart';
import '../../../queue/domain/entities/queue_ticket.dart';
import '../../data/repositories/history_repository.dart';

class HistoryState {
  const HistoryState({
    this.records = const <QueueTicket>[],
    this.selectedFilter = 'Todos',
    this.searchQuery = '',
    this.isLoading = false,
    this.isExporting = false,
    this.errorMessage,
  });

  final List<QueueTicket> records;
  final String selectedFilter;
  final String searchQuery;
  final bool isLoading;
  final bool isExporting;
  final String? errorMessage;

  List<QueueTicket> get filteredRecords {
    final q = searchQuery.trim().toLowerCase();
    return records.where((t) {
      final matchFilter = switch (selectedFilter) {
        'Concluídos' => t.status == QueueStatus.completed,
        'Ausentes' =>
          t.status == QueueStatus.absent || t.status == QueueStatus.cancelled,
        _ => true,
      };
      final matchQuery =
          q.isEmpty ||
          t.patientName.toLowerCase().contains(q) ||
          t.cpf.toLowerCase().contains(q) ||
          t.protocol.toLowerCase().contains(q) ||
          t.ticketCode.toLowerCase().contains(q);
      return matchFilter && matchQuery;
    }).toList();
  }

  HistoryState copyWith({
    List<QueueTicket>? records,
    String? selectedFilter,
    String? searchQuery,
    bool? isLoading,
    bool? isExporting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return HistoryState(
      records: records ?? this.records,
      selectedFilter: selectedFilter ?? this.selectedFilter,
      searchQuery: searchQuery ?? this.searchQuery,
      isLoading: isLoading ?? this.isLoading,
      isExporting: isExporting ?? this.isExporting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ExportedHistoryFile {
  const ExportedHistoryFile({required this.bytes, required this.result});

  final Uint8List bytes;
  final ExportedFileResult result;
}

class HistoryNotifier extends Notifier<HistoryState> {
  @override
  HistoryState build() => const HistoryState();

  IHistoryRepository get _repository => ref.read(historyRepositoryProvider);
  IFileExportService get _fileExporter => ref.read(fileExportServiceProvider);

  Future<void> loadHistory({String? filter, String? search}) async {
    final nextFilter = filter ?? state.selectedFilter;
    final nextSearch = search ?? state.searchQuery;
    final apiStatus = switch (nextFilter) {
      'Concluídos' => 'ATENDIDO',
      'Ausentes' => 'AUSENTE',
      _ => null,
    };

    state = state.copyWith(
      selectedFilter: nextFilter,
      searchQuery: nextSearch,
      isLoading: true,
      clearError: true,
    );

    try {
      final items = await _repository.getHistory(
        status: apiStatus,
        search: nextSearch.trim().isEmpty ? null : nextSearch.trim(),
      );
      state = state.copyWith(
        records: items,
        isLoading: false,
        clearError: true,
      );
    } catch (e) {
      final msg = e is AppException ? e.message : e.toString();
      state = state.copyWith(isLoading: false, errorMessage: msg);
    }
  }

  void setFilter(String filter) {
    loadHistory(filter: filter);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  Future<QueueTicket?> fetchAuditDetail(String id) async {
    try {
      return await _repository.getHistoryAuditById(id);
    } catch (_) {
      return null;
    }
  }

  Future<ExportedHistoryFile?> exportCsv() async {
    state = state.copyWith(isExporting: true, clearError: true);
    try {
      final bytes = await _repository.exportHistoryCsvBytes();
      if (bytes.isEmpty) {
        state = state.copyWith(
          isExporting: false,
          errorMessage: 'O servidor retornou um CSV vazio.',
        );
        return null;
      }

      final dateTag = DateTime.now().toIso8601String().substring(0, 10);
      final fileName = 'filafacil-historico-$dateTag.csv';
      final result = await _fileExporter.exportBytes(
        bytes: bytes,
        fileName: fileName,
        mimeType: 'text/csv',
      );
      state = state.copyWith(isExporting: false);
      return ExportedHistoryFile(bytes: bytes, result: result);
    } catch (e) {
      final msg = e is AppException ? e.message : e.toString();
      state = state.copyWith(isExporting: false, errorMessage: msg);
      return null;
    }
  }

  Future<void> shareExportedHistory(ExportedHistoryFile exported) async {
    await _fileExporter.shareFile(
      bytes: exported.bytes,
      fileName: exported.result.fileName,
      mimeType: exported.result.mimeType,
      localFilePath: exported.result.localFilePath,
      subject: 'Histórico de Atendimentos FilaFácil UBS',
    );
  }

  /// Limpa registros sensíveis de histórico em memória ao encerrar a sessão.
  void clearSessionData() {
    state = const HistoryState();
  }
}

final historyProvider = NotifierProvider<HistoryNotifier, HistoryState>(
  HistoryNotifier.new,
);

