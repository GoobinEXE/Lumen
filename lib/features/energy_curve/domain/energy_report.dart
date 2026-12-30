import 'package:noa/core/time/civil_day.dart';

import '../../routine_mood/domain/mood_entry.dart';
import 'energy_curve.dart';
import 'energy_filter.dart';
import 'energy_period.dart';

/// Média, mínimo e máximo de um conjunto de níveis de 1 a 5.
class LevelStats {
  const LevelStats({
    required this.mean,
    required this.min,
    required this.max,
    required this.count,
  });

  /// `null` sem nenhum nível: a lacuna continua lacuna.
  static LevelStats? of(Iterable<double> levels) {
    if (levels.isEmpty) return null;
    var sum = 0.0;
    var min = double.infinity;
    var max = double.negativeInfinity;
    var count = 0;
    for (final level in levels) {
      sum += level;
      if (level < min) min = level;
      if (level > max) max = level;
      count++;
    }
    return LevelStats(mean: sum / count, min: min, max: max, count: count);
  }

  final double mean;
  final double min;
  final double max;
  final int count;
}

/// Check-ins agrupados (um dia, um bloco de horas, um dia da semana).
class EnergyGroup {
  EnergyGroup(this.entries)
    : energy = LevelStats.of(entries.map((e) => energyLevel(e.energy))),
      focus = LevelStats.of(entries.map((e) => focusLevel(e.focus)));

  final List<MoodEntry> entries;
  final LevelStats? energy;
  final LevelStats? focus;

  int get count => entries.length;
  bool get isEmpty => entries.isEmpty;

  /// Dias diferentes com check-in.
  int get dayCount => {for (final e in entries) civilDayKey(e.day)}.length;
}

class EnergyDay {
  const EnergyDay(this.day, this.group);

  final DateTime day;
  final EnergyGroup group;
}

/// Um dia com sono lido e energia registrada.
class SleepEnergyDay {
  const SleepEnergyDay(this.day, this.sleepHours, this.energy);

  final DateTime day;
  final double sleepHours;
  final double energy;
}

/// Tudo que a tela Energia e foco mostra de um período, já filtrado. Só conta
/// o que foi registrado: nenhum valor é estimado.
class EnergyReport {
  EnergyReport._({
    required this.period,
    required this.totalInPeriod,
    required this.all,
    required this.previous,
    required this.days,
    required this.byHour,
    required this.byWeekday,
    required this.byDayPart,
    required this.focusCounts,
  });

  factory EnergyReport.build({
    required EnergyPeriod period,
    required List<MoodEntry> checkIns,
    EnergyFilter filter = const EnergyFilter(),
  }) {
    final before = period.previous;
    var total = 0;
    final current = <MoodEntry>[];
    final earlier = <MoodEntry>[];
    for (final entry in checkIns) {
      // O fechamento resume o dia inteiro: não é um momento dele.
      if (entry.isDayClosing) continue;
      if (period.contains(entry.day)) {
        total++;
        if (filter.matches(entry)) current.add(entry);
      } else if (before.contains(entry.day) && filter.matches(entry)) {
        earlier.add(entry);
      }
    }
    current.sort((a, b) => a.timestamp.compareTo(b.timestamp));

    final perDay = <String, List<MoodEntry>>{};
    final perBlock = <int, List<MoodEntry>>{};
    final perWeekday = <int, List<MoodEntry>>{};
    final perPart = <DayPart, List<MoodEntry>>{};
    final focusCounts = {for (final state in FocusState.values) state: 0};
    for (final entry in current) {
      (perDay[civilDayKey(entry.day)] ??= []).add(entry);
      (perBlock[entry.timestamp.hour ~/ hourBlock] ??= []).add(entry);
      (perWeekday[entry.day.weekday] ??= []).add(entry);
      (perPart[DayPart.of(entry.timestamp)] ??= []).add(entry);
      focusCounts[entry.focus] = focusCounts[entry.focus]! + 1;
    }

    return EnergyReport._(
      period: period,
      totalInPeriod: total,
      all: EnergyGroup(current),
      previous: EnergyGroup(earlier),
      days: [
        for (final day in period.days)
          EnergyDay(day, EnergyGroup(perDay[civilDayKey(day)] ?? const [])),
      ],
      // A lista começa às 6 h: a madrugada fecha o dia, não abre.
      byHour: {
        for (var i = 0; i < 24 ~/ hourBlock; i++)
          if (perBlock[(i + 2) % (24 ~/ hourBlock)] case final entries?)
            (i + 2) % (24 ~/ hourBlock) * hourBlock: EnergyGroup(entries),
      },
      byWeekday: {
        for (var i = 0; i < 7; i++)
          (period.firstWeekday - 1 + i) % 7 + 1: EnergyGroup(
            perWeekday[(period.firstWeekday - 1 + i) % 7 + 1] ?? const [],
          ),
      },
      byDayPart: {
        for (final part in DayPart.values)
          if (perPart[part] case final entries?) part: EnergyGroup(entries),
      },
      focusCounts: focusCounts,
    );
  }

  /// Horas em cada bloco de "Por hora do dia".
  static const hourBlock = 3;

  /// Menos que isso, em qualquer dos dois períodos, não vira comparação.
  static const minToCompare = 5;

  /// Mínimo de check-ins, em dias diferentes, para uma parte do dia entrar em
  /// melhor e pior.
  static const minPerDayPart = 3;

  /// Diferença de média a partir da qual uma parte do dia se destaca.
  static const minDayPartGap = 0.5;

  final EnergyPeriod period;

  /// Check-ins do período antes dos filtros, sem o fechamento do dia.
  final int totalInPeriod;
  final EnergyGroup all;
  final EnergyGroup previous;

  /// Um item por dia do período, inclusive os sem check-in.
  final List<EnergyDay> days;

  /// Hora de início do bloco → check-ins. Só blocos com check-in.
  final Map<int, EnergyGroup> byHour;

  /// 1 (segunda) a 7 (domingo) → check-ins, na ordem da semana da pessoa.
  final Map<int, EnergyGroup> byWeekday;
  final Map<DayPart, EnergyGroup> byDayPart;
  final Map<FocusState, int> focusCounts;

  bool get canCompare =>
      all.count >= minToCompare && previous.count >= minToCompare;

  /// Parte do dia com a maior e a menor energia média, quando as duas têm
  /// amostra suficiente e a diferença aparece na escala.
  ({DayPart best, DayPart worst})? get dayPartExtremes {
    final ranked = [
      for (final MapEntry(:key, :value) in byDayPart.entries)
        if (value.dayCount >= minPerDayPart) (key, value.energy!.mean),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    if (ranked.length < 2) return null;
    if (ranked.first.$2 - ranked.last.$2 < minDayPartGap) return null;
    return (best: ranked.first.$1, worst: ranked.last.$1);
  }

  /// Dias com os dois dados. [sleepHoursByDay] usa [civilDayKey] do dia em
  /// que a pessoa acordou.
  List<SleepEnergyDay> sleepEnergyDays(Map<String, double> sleepHoursByDay) => [
    for (final day in days)
      if (day.group.energy case final energy?)
        if (sleepHoursByDay[civilDayKey(day.day)] case final hours?)
          SleepEnergyDay(day.day, hours, energy.mean),
  ];
}
