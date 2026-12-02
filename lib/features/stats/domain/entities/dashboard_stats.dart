import 'package:equatable/equatable.dart';

class SpecialtyMetric extends Equatable {
  const SpecialtyMetric({
    required this.name,
    required this.count,
    required this.fraction,
  });

  final String name;
  final int count;
  final double fraction;

  @override
  List<Object?> get props => [name, count, fraction];
}

class HourlyFlowPoint extends Equatable {
  const HourlyFlowPoint({required this.hour, required this.count});

  final String hour;
  final int count;

  @override
  List<Object?> get props => [hour, count];
}

/// Métricas consolidadas de `/api/stats/dashboard` e `/api/stats/reports`.
class DashboardStats extends Equatable {
  const DashboardStats({
    this.waitingCount = 0,
    this.inProgressCount = 0,
    this.finishedCount = 0,
    this.absentCount = 0,
    this.averageWaitTimeMinutes = 0,
    this.withinSusGoalPercentage = 0,
    this.absenteeismRate,
    this.byPriority = const <String, int>{},
    this.bySpecialty = const <SpecialtyMetric>[],
    this.hourlyFlow = const <HourlyFlowPoint>[],
  });

  final int waitingCount;
  final int inProgressCount;
  final int finishedCount;
  final int absentCount;
  final double averageWaitTimeMinutes;
  final double withinSusGoalPercentage;
  final double? absenteeismRate;
  final Map<String, int> byPriority;
  final List<SpecialtyMetric> bySpecialty;
  final List<HourlyFlowPoint> hourlyFlow;

  int get activeNowCount => waitingCount + inProgressCount;

  double get absenceRatePercentage {
    if (absenteeismRate != null) return absenteeismRate!;
    final total = finishedCount + absentCount;
    if (total <= 0) return 0;
    return (absentCount / total) * 100;
  }

  factory DashboardStats.fromApi({
    required Map<String, dynamic> dashboardJson,
    Map<String, dynamic>? reportJson,
  }) {
    final r = reportJson ?? const <String, dynamic>{};

    // "Na Fila Agora" (tempo real do dashboard, com fallback no relatório)
    final waiting =
        (dashboardJson['totalWaiting'] as num?)?.toInt() ??
        (dashboardJson['waitingCount'] as num?)?.toInt() ??
        (r['totalWaiting'] as num?)?.toInt() ??
        0;

    final inProgress =
        (dashboardJson['totalInConsultation'] as num?)?.toInt() ??
        (dashboardJson['inProgressCount'] as num?)?.toInt() ??
        0;

    // "Total Atendidos" no período selecionado (reports -> dashboard)
    final finished =
        (r['totalAttended'] as num?)?.toInt() ??
        (r['totalServed'] as num?)?.toInt() ??
        (r['finishedCount'] as num?)?.toInt() ??
        (r['totalFinished'] as num?)?.toInt() ??
        (dashboardJson['totalAttendedToday'] as num?)?.toInt() ??
        (dashboardJson['finishedTodayCount'] as num?)?.toInt() ??
        0;

    // "Ausentes" no período selecionado
    final absent =
        (r['totalAbsent'] as num?)?.toInt() ??
        (r['absentCount'] as num?)?.toInt() ??
        (dashboardJson['totalAbsentToday'] as num?)?.toInt() ??
        (dashboardJson['absentCount'] as num?)?.toInt() ??
        0;

    // "Espera Média" em minutos
    final avgWait =
        (r['averageWaitMinutes'] as num?)?.toDouble() ??
        (r['averageWaitTimeMinutes'] as num?)?.toDouble() ??
        (dashboardJson['averageWaitMinutes'] as num?)?.toDouble() ??
        (dashboardJson['averageWaitTimeMinutes'] as num?)?.toDouble() ??
        0;

    // Taxa de absenteísmo vinda da API
    final absRate =
        (r['absenteeismRate'] as num?)?.toDouble() ??
        (dashboardJson['absenteeismRate'] as num?)?.toDouble();

    // Pontualidade / Meta SUS (<= 20 min)
    final susGoal =
        (r['withinSusGoalPercentage'] as num?)?.toDouble() ??
        (r['punctualityPercent'] as num?)?.toDouble() ??
        (dashboardJson['withinSusGoalPercentage'] as num?)?.toDouble() ??
        (dashboardJson['punctualityPercent'] as num?)?.toDouble() ??
        ((r['targetMet'] == true || dashboardJson['isSusTargetMet'] == true) &&
                finished > 0
            ? 100.0
            : 0.0);

    final rawByPriority =
        r['byPriority'] ??
        dashboardJson['byPriority'] ??
        const <String, dynamic>{};
    final byPriority = <String, int>{};
    if (rawByPriority is Map) {
      for (final entry in rawByPriority.entries) {
        final v = entry.value;
        if (v is num) {
          byPriority[entry.key.toString()] = v.toInt();
        }
      }
    }

    final bySpecialty = _parseSpecialties(
      r['bySpecialty'] ?? dashboardJson['bySpecialty'],
    );
    final hourlyFlow = _parseHourly(
      r['hourlyDistribution'] ??
          r['hourlyFlow'] ??
          r['byHour'] ??
          dashboardJson['hourlyDistribution'] ??
          dashboardJson['hourlyFlow'],
    );

    return DashboardStats(
      waitingCount: waiting,
      inProgressCount: inProgress,
      finishedCount: finished,
      absentCount: absent,
      averageWaitTimeMinutes: avgWait,
      withinSusGoalPercentage: susGoal,
      absenteeismRate: absRate,
      byPriority: byPriority,
      bySpecialty: bySpecialty,
      hourlyFlow: hourlyFlow,
    );
  }

  static List<SpecialtyMetric> _parseSpecialties(dynamic raw) {
    final items = <({String name, int count, double? pct})>[];
    if (raw is Map) {
      for (final entry in raw.entries) {
        if (entry.value is num) {
          items.add((
            name: entry.key.toString(),
            count: (entry.value as num).toInt(),
            pct: null,
          ));
        }
      }
    } else if (raw is List) {
      for (final item in raw.whereType<Map>()) {
        final name =
            (item['specialty'] ?? item['name'] ?? '').toString().trim();
        final rawCount = item['count'] ?? item['total'] ?? 0;
        final count = rawCount is num ? rawCount.toInt() : 0;
        final rawPct = item['percentage'];
        final pct = rawPct is num ? rawPct.toDouble() / 100.0 : null;
        if (name.isNotEmpty) {
          items.add((name: name, count: count, pct: pct));
        }
      }
    }
    if (items.isEmpty) return const <SpecialtyMetric>[];
    final total = items.fold<int>(0, (sum, e) => sum + e.count);
    items.sort((a, b) => b.count.compareTo(a.count));
    return items
        .map(
          (e) => SpecialtyMetric(
            name: e.name,
            count: e.count,
            fraction: e.pct ?? (total > 0 ? e.count / total : 0),
          ),
        )
        .toList();
  }

  static String _shortHourLabel(String rawHour) {
    final trimmed = rawHour.trim();
    final colonMatch = RegExp(r'^(\d{1,2}):\d{2}$').firstMatch(trimmed);
    if (colonMatch != null) {
      return '${colonMatch.group(1)!.padLeft(2, '0')}h';
    }
    return trimmed;
  }

  static List<HourlyFlowPoint> _parseHourly(dynamic raw) {
    final points = <HourlyFlowPoint>[];
    if (raw is Map) {
      for (final entry in raw.entries) {
        if (entry.value is num) {
          points.add(
            HourlyFlowPoint(
              hour: _shortHourLabel(entry.key.toString()),
              count: (entry.value as num).toInt(),
            ),
          );
        }
      }
    } else if (raw is List) {
      for (final item in raw.whereType<Map>()) {
        final hour = (item['hour'] ?? item['label'] ?? '').toString();
        final rawCount = item['count'] ?? item['total'] ?? 0;
        final count = rawCount is num ? rawCount.toInt() : 0;
        if (hour.isNotEmpty) {
          points.add(
            HourlyFlowPoint(hour: _shortHourLabel(hour), count: count),
          );
        }
      }
    }
    return points;
  }

  static const DashboardStats mockDefault = DashboardStats(
    waitingCount: 5,
    inProgressCount: 2,
    finishedCount: 18,
    absentCount: 1,
    averageWaitTimeMinutes: 14.5,
    withinSusGoalPercentage: 92.5,
    byPriority: <String, int>{
      'NORMAL': 8,
      'PREFERENCIAL_60': 5,
      'PREFERENCIAL_80': 3,
      'GESTANTE': 2,
      'URGENCIA_MANCHESTER': 1,
    },
    bySpecialty: <SpecialtyMetric>[
      SpecialtyMetric(name: 'Clínica Geral', count: 8, fraction: 0.44),
      SpecialtyMetric(name: 'Pediatria', count: 5, fraction: 0.28),
      SpecialtyMetric(name: 'Odontologia', count: 3, fraction: 0.17),
      SpecialtyMetric(name: 'Ginecologia', count: 2, fraction: 0.11),
    ],
    hourlyFlow: <HourlyFlowPoint>[
      HourlyFlowPoint(hour: '07h', count: 3),
      HourlyFlowPoint(hour: '08h', count: 6),
      HourlyFlowPoint(hour: '09h', count: 5),
      HourlyFlowPoint(hour: '10h', count: 4),
      HourlyFlowPoint(hour: '11h', count: 2),
      HourlyFlowPoint(hour: '14h', count: 4),
      HourlyFlowPoint(hour: '15h', count: 2),
    ],
  );

  @override
  List<Object?> get props => [
    waitingCount,
    inProgressCount,
    finishedCount,
    absentCount,
    averageWaitTimeMinutes,
    withinSusGoalPercentage,
    absenteeismRate,
    byPriority,
    bySpecialty,
    hourlyFlow,
  ];
}
