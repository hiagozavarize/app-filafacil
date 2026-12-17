import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../utils/privacy_mask.dart';

class ExportedFileResult {
  const ExportedFileResult({
    required this.fileName,
    required this.savedLocation,
    required this.mimeType,
    this.localFilePath,
    this.savedDirectly = true,
  });

  final String fileName;
  final String savedLocation;
  final String mimeType;
  final String? localFilePath;
  final bool savedDirectly;
}

abstract interface class IFileExportService {
  Future<ExportedFileResult> exportBytes({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  });

  Future<void> shareFile({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    String? localFilePath,
    String? subject,
  });
}

/// Serviço multiplataforma para salvar relatórios na pasta Downloads (Android/Desktop)
/// ou acionar a folha de compartilhamento / download do sistema (iOS/Web).
class DefaultFileExportService implements IFileExportService {
  const DefaultFileExportService();

  static const MethodChannel _downloadsChannel = MethodChannel(
    'br.com.filafacil.filafacil_ubs/downloads',
  );

  @override
  Future<ExportedFileResult> exportBytes({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    final safeFileName = PrivacyMask.sanitizeFileName(fileName);
    if (kIsWeb) {
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[
            XFile.fromData(bytes, name: safeFileName, mimeType: mimeType),
          ],
          subject: safeFileName,
        ),
      );
      return ExportedFileResult(
        fileName: safeFileName,
        savedLocation: safeFileName,
        mimeType: mimeType,
        savedDirectly: false,
      );
    }

    // Garante sempre uma cópia local para permitir compartilhamento/abertura posterior.
    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}/$safeFileName');
    await tempFile.writeAsBytes(bytes, flush: true);

    if (Platform.isAndroid) {
      try {
        final savedPath = await _downloadsChannel.invokeMethod<String>(
          'saveToDownloads',
          <String, dynamic>{
            'fileName': safeFileName,
            'mimeType': mimeType,
            'bytes': bytes,
          },
        );
        if (savedPath != null && savedPath.isNotEmpty) {
          return ExportedFileResult(
            fileName: safeFileName,
            savedLocation: savedPath,
            mimeType: mimeType,
            localFilePath: tempFile.path,
            savedDirectly: true,
          );
        }
      } catch (_) {
        // Segue para fallback com folha de compartilhamento nativa.
      }
    }

    if (Platform.isMacOS || Platform.isLinux || Platform.isWindows) {
      final downloadsDir = await getDownloadsDirectory();
      if (downloadsDir != null) {
        final outFile = File('${downloadsDir.path}/$safeFileName');
        await outFile.writeAsBytes(bytes, flush: true);
        return ExportedFileResult(
          fileName: safeFileName,
          savedLocation: outFile.path,
          mimeType: mimeType,
          localFilePath: outFile.path,
          savedDirectly: true,
        );
      }
    }

    final docsDir = await getApplicationDocumentsDirectory();
    final docsFile = File('${docsDir.path}/$safeFileName');
    await docsFile.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[
          XFile(docsFile.path, name: safeFileName, mimeType: mimeType),
        ],
        subject: safeFileName,
      ),
    );

    return ExportedFileResult(
      fileName: safeFileName,
      savedLocation: docsFile.path,
      mimeType: mimeType,
      localFilePath: docsFile.path,
      savedDirectly: false,
    );
  }

  @override
  Future<void> shareFile({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    String? localFilePath,
    String? subject,
  }) async {
    if (!kIsWeb && localFilePath != null && File(localFilePath).existsSync()) {
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[
            XFile(localFilePath, name: fileName, mimeType: mimeType),
          ],
          subject: subject ?? fileName,
        ),
      );
      return;
    }

    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[
          XFile.fromData(bytes, name: fileName, mimeType: mimeType),
        ],
        subject: subject ?? fileName,
      ),
    );
  }
}

final fileExportServiceProvider = Provider<IFileExportService>((ref) {
  return const DefaultFileExportService();
});
