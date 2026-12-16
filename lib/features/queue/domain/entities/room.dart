import 'package:equatable/equatable.dart';

/// Entidade de consultório/sala retornada por `/api/rooms`.
class Room extends Equatable {
  const Room({
    required this.id,
    required this.name,
    required this.specialty,
    this.label,
    this.status = 'DISPONIVEL',
    this.currentDoctor,
  });

  final String id;
  final String name;
  final String specialty;
  final String? label;
  final String status;
  final String? currentDoctor;

  bool get isAvailable {
    final normalized = status.toUpperCase().trim();
    return normalized == 'DISPONIVEL' ||
        normalized == 'AVAILABLE' ||
        normalized == 'LIVRE' ||
        normalized == 'ACTIVE';
  }

  /// Lista padrão de contingência caso o servidor ainda não tenha salas cadastradas.
  static const List<Room> defaultFallbackRooms = <Room>[
    Room(
      id: '',
      name: 'Consultório 01',
      label: 'Consultório Médico',
      specialty: 'Clínica Geral',
      status: 'DISPONIVEL',
    ),
    Room(
      id: '',
      name: 'Consultório 02',
      label: 'Consultório Odontológico',
      specialty: 'Odontologia',
      status: 'DISPONIVEL',
    ),
    Room(
      id: '',
      name: 'Consultório 03',
      label: 'Consultório Ginecológico',
      specialty: 'Ginecologia',
      status: 'DISPONIVEL',
    ),
    Room(
      id: '',
      name: 'Consultório 04',
      label: 'Consultório Pediátrico',
      specialty: 'Pediatria',
      status: 'DISPONIVEL',
    ),
  ];

  static String _mapServiceEnumToLabel(String raw) {
    return switch (raw.toUpperCase().trim()) {
      'CLINICO_GERAL' => 'Clínica Geral',
      'PEDIATRIA' => 'Pediatria',
      'GINECOLOGIA' => 'Ginecologia',
      'ODONTOLOGIA' => 'Odontologia',
      'ENFERMAGEM' => 'Enfermagem',
      'VACINACAO' => 'Vacinação',
      'TRIAGEM' => 'Triagem',
      'CURATIVO' => 'Curativo',
      'FARMACIA' => 'Farmácia',
      'CONSULTA_MEDICA' => 'Consulta Médica',
      _ => raw.trim().isNotEmpty ? raw.trim() : 'Clínica Geral',
    };
  }

  factory Room.fromJson(Map<String, dynamic> json) {
    final assignedUser = json['assignedUser'] as Map<String, dynamic>?;
    final rawSpecialty =
        (json['specialty'] as String?) ??
        (json['defaultService'] as String?) ??
        'CLINICO_GERAL';
    final rawDoctor =
        (json['assignedProfessional'] as String?)?.trim() ??
        (assignedUser?['name'] as String?)?.trim() ??
        (json['currentDoctor'] as String?)?.trim();

    return Room(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] as String?)?.trim().isNotEmpty == true
          ? (json['name'] as String).trim()
          : 'Consultório 01',
      label: (json['label'] as String?)?.trim(),
      specialty: _mapServiceEnumToLabel(rawSpecialty),
      status: (json['status'] as String?) ?? 'DISPONIVEL',
      currentDoctor: (rawDoctor != null && rawDoctor.isNotEmpty)
          ? rawDoctor
          : null,
    );
  }

  Map<String, dynamic> toCreateJson() {
    return <String, dynamic>{
      'name': name,
      if (label != null && label!.isNotEmpty) 'label': label,
      'specialty': specialty,
      'defaultService': specialty,
    };
  }

  @override
  List<Object?> get props => [
    id,
    name,
    specialty,
    label,
    status,
    currentDoctor,
  ];
}
