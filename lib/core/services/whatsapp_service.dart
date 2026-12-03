import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../features/queue/domain/entities/queue_ticket.dart';
import '../utils/input_formatters.dart';

/// Utilitário para normalização de telefone brasileiro e geração da mensagem
/// padrão de confirmação de agendamento na fila pelo WhatsApp.
class WhatsAppMessageHelper {
  const WhatsAppMessageHelper._();

  /// Normaliza o telefone brasileiro para o formato internacional exigido pelo
  /// WhatsApp (`55` + DDD + número, com 12 ou 13 dígitos).
  /// Retorna `null` se o número não tiver ao menos 10 dígitos (DDD + número).
  static String? normalizeBrazilPhone(String rawPhone) {
    var digits = digitsOnly(rawPhone);
    if (digits.startsWith('0') && digits.length > 10) {
      digits = digits.substring(1);
    }
    if ((digits.length == 12 || digits.length == 13) &&
        digits.startsWith('55')) {
      return digits;
    }
    if (digits.length == 10 || digits.length == 11) {
      return '55$digits';
    }
    return null;
  }

  /// Gera a mensagem padrão confirmando o agendamento e a senha do paciente na fila da UBS.
  static String buildConfirmationMessage(QueueTicket ticket) {
    final buffer = StringBuffer()
      ..writeln('Olá, *${ticket.patientName}*!')
      ..writeln(
        'Seu agendamento na fila pelo *FilaFácil UBS* está confirmado!',
      )
      ..writeln()
      ..writeln('• *Senha:* ${ticket.ticketCode}')
      ..writeln('• *Unidade:* ${ticket.ubsName}')
      ..writeln('• *Atendimento:* ${ticket.specialty} (${ticket.room})')
      ..writeln('• *Prioridade:* ${ticket.priorityLabel}')
      ..writeln(
        '• *Data e Horário:* ${ticket.scheduledDate} às ${ticket.scheduledTime}',
      )
      ..writeln('• *Protocolo:* ${ticket.protocol}')
      ..writeln()
      ..write(
        'Por favor, compareça à unidade com documento oficial com foto e Cartão SUS.',
      );
    return buffer.toString();
  }
}

/// Contrato de abertura do WhatsApp com a mensagem de confirmação preenchida.
abstract class IWhatsAppService {
  Future<bool> sendMessage({
    required String normalizedPhone,
    required String message,
  });
}

/// Implementação padrão que tenta abrir diretamente o app WhatsApp instalado
/// (`whatsapp://send`) e usa `https://wa.me/` como fallback universal.
class DefaultWhatsAppService implements IWhatsAppService {
  const DefaultWhatsAppService();

  @override
  Future<bool> sendMessage({
    required String normalizedPhone,
    required String message,
  }) async {
    final encodedText = Uri.encodeComponent(message);
    final whatsappAppUri = Uri.parse(
      'whatsapp://send?phone=$normalizedPhone&text=$encodedText',
    );
    final waMeUri = Uri.parse(
      'https://wa.me/$normalizedPhone?text=$encodedText',
    );

    try {
      if (await canLaunchUrl(whatsappAppUri)) {
        final openedApp = await launchUrl(
          whatsappAppUri,
          mode: LaunchMode.externalApplication,
        );
        if (openedApp) return true;
      }
    } catch (_) {
      // Fallback para o link universal wa.me abaixo.
    }

    try {
      final openedExternal = await launchUrl(
        waMeUri,
        mode: LaunchMode.externalApplication,
      );
      if (openedExternal) return true;
    } catch (_) {
      // Tenta modo padrão da plataforma caso externalApplication falhe.
    }

    return launchUrl(waMeUri, mode: LaunchMode.platformDefault);
  }
}

final whatsAppServiceProvider = Provider<IWhatsAppService>(
  (ref) => const DefaultWhatsAppService(),
);
