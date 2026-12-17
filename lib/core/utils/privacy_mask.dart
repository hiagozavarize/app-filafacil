import 'input_formatters.dart';

/// Utilitários de privacidade (LGPD) e sanitização para evitar exposição de
/// dados pessoais sensíveis (CPF, Cartão SUS/CNS, telefone) na interface,
/// em logs, em mensagens de erro e em nomes de arquivos exportados.
final class PrivacyMask {
  const PrivacyMask._();

  /// Mascara CPF no padrão LGPD: `412.890.123-00` -> `***.890.123-**`.
  static String maskCpf(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final digits = digitsOnly(trimmed);
    if (digits.length == 11) {
      return '***.${digits.substring(3, 6)}.${digits.substring(6, 9)}-**';
    }
    if (digits.length >= 6) {
      final visible = digits.substring(digits.length - 4);
      return '***.***.*$visible';
    }
    return '***.***.***-**';
  }

  /// Mascara Cartão Nacional de Saúde (CNS / Cartão SUS) preservando apenas
  /// o prefixo (3 dígitos) e os últimos 4 dígitos: `892 **** **** 0001`.
  static String maskSusCard(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final digits = digitsOnly(trimmed);
    if (digits.length >= 11) {
      final prefix = digits.substring(0, 3);
      final suffix = digits.substring(digits.length - 4);
      return '$prefix **** **** $suffix';
    }
    if (digits.length >= 4) {
      return '**** ${digits.substring(digits.length - 4)}';
    }
    return '*** **** **** ****';
  }

  /// Mascara telefone brasileiro preservando DDD e últimos 4 dígitos:
  /// `(99) 98412-5590` -> `(99) *****-5590`.
  static String maskPhone(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    var digits = digitsOnly(trimmed);
    if (digits.startsWith('55') && digits.length >= 12) {
      digits = digits.substring(2);
    }
    if (digits.length == 11) {
      return '(${digits.substring(0, 2)}) *****-${digits.substring(7)}';
    }
    if (digits.length == 10) {
      return '(${digits.substring(0, 2)}) ****-${digits.substring(6)}';
    }
    if (digits.length >= 4) {
      return '****-${digits.substring(digits.length - 4)}';
    }
    return '(**) *****-****';
  }

  /// Sanitiza nome de arquivo para impedir path traversal (`../`, `/` ou `\`).
  static String sanitizeFileName(String raw) {
    final baseName = raw.replaceAll('\\', '/').split('/').last.trim();
    final cleaned = baseName
        .replaceAll(RegExp(r'\.\.+'), '_')
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    if (cleaned.isEmpty || cleaned == '.' || cleaned == '..') {
      return 'relatorio_filafacil.dat';
    }
    return cleaned;
  }

  /// Sanitiza mensagens de erro vindas da API para não vazar stack traces,
  /// queries SQL/Prisma, páginas HTML ou tokens para a interface do usuário.
  static String? sanitizeErrorMessage(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final lower = trimmed.toLowerCase();
    if (lower.contains('<!doctype') ||
        lower.contains('<html') ||
        lower.contains('<body')) {
      return 'Serviço temporariamente indisponível. Tente novamente em instantes.';
    }

    if (trimmed.contains("Can't reach database server") ||
        trimmed.contains('Invalid `prisma.') ||
        lower.contains('prisma') ||
        lower.contains('sequelize') ||
        lower.contains('postgres') ||
        lower.contains('sqlstate') ||
        lower.contains('econnrefused') ||
        lower.contains('stacktrace') ||
        lower.contains('at /app/') ||
        lower.contains('bearer ')) {
      return 'Erro interno temporário no servidor. Tente novamente em instantes.';
    }

    if (trimmed.length > 220) {
      return '${trimmed.substring(0, 217)}...';
    }
    return trimmed;
  }
}
