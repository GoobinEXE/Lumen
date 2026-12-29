import 'dart:math' as math;

import '../../../core/time/civil_day.dart';
import '../../../integrations/health/models/daily_recovery_snapshot.dart';
import '../../../integrations/health/models/sleep_record.dart';
import '../../bedtime/domain/bedtime.dart';
import '../../routine_mood/domain/mood_entry.dart';
import 'pattern_finding.dart';

/// Compara os dias com e sem cada fator (docs/FASE_3.md, etapa 3.1).
class PatternEngine {
  const PatternEngine._();

  /// Folga para o arredondamento do double: 1 - 0.8 dá 0.19999999999999996 e
  /// ainda são 20 pontos.
  static const _tolerance = 1e-9;

  /// [today] é o dia do Lumen de agora: o período conta dele para trás, e
  /// passos, exercício e luz do dia de hoje ficam de fora por estarem
  /// incompletos. [sleepTime] (HH:mm) e [workDays] (1–7) vêm do ritmo do
  /// Perfil; sem eles, a regra que depende deles não entra.
  static PatternReport analyze({
    required List<MoodEntry> moodEntries,
    required List<SleepRecord> sleepRecords,
    required List<DailyRecoverySnapshot> recoverySnapshots,
    required DateTime today,
    required int periodDays,
    String? sleepTime,
    List<int> workDays = const [],
  }) {
    final days = _daysOf(
      moodEntries: moodEntries,
      sleepRecords: sleepRecords,
      recoverySnapshots: recoverySnapshots,
      today: today,
      periodDays: periodDays,
    );
    final workWeekdays = workDays.toSet();

    final compared = [
      _compare(
        days,
        PatternRule.remHardDay,
        PatternOutcome.hardDay,
        (d) => _lowRem(d.nightBefore),
      ),
      _compare(
        days,
        PatternRule.shortSleepHardDay,
        PatternOutcome.hardDay,
        (d) => d.nightBefore?.hasSleepDeficit,
      ),
      if (plannedBedtime(today, sleepTime) != null)
        _compare(
          days,
          PatternRule.lateBedtimeHardDay,
          PatternOutcome.hardDay,
          (d) => _sleptLate(d.nightBefore, sleepTime),
        ),
      _compare(
        days,
        PatternRule.hrvHardDay,
        PatternOutcome.hardDay,
        (d) => d.recovery?.hrvMs == null ? null : d.recovery!.hasLowHrv,
      ),
      _compare(
        days,
        PatternRule.movementHardDay,
        PatternOutcome.hardDay,
        (d) => d.finishedRecovery?.steps == null
            ? null
            : d.finishedRecovery!.hasLowSteps,
      ),
      _compare(
        days,
        PatternRule.daylightLowMood,
        PatternOutcome.lowMood,
        (d) => d.finishedRecovery?.timeInDaylightMinutes == null
            ? null
            : d.finishedRecovery!.hasLowDaylight,
      ),
      _compare(
        days,
        PatternRule.noiseOverload,
        PatternOutcome.overload,
        (d) => _loud(d.recovery),
      ),
      if (workWeekdays.isNotEmpty && workWeekdays.length < 7)
        _compare(
          days,
          PatternRule.workdayOverload,
          PatternOutcome.overload,
          (d) => workWeekdays.contains(d.date.weekday),
        ),
      _compare(
        days,
        PatternRule.goodSleepGoodDay,
        PatternOutcome.goodDay,
        (d) => d.nightBefore == null ? null : d.nightBefore!.totalHours >= 7,
      ),
      _compare(
        days,
        PatternRule.exerciseGoodDay,
        PatternOutcome.goodDay,
        (d) => _exercised(d.finishedRecovery),
      ),
      if (days.any((d) => d.marked(IntakeTag.alcohol)))
        _compare(
          days,
          PatternRule.alcoholRem,
          PatternOutcome.lowRem,
          (d) => d.marked(IntakeTag.alcohol),
        ),
      if (days.any((d) => d.marked(IntakeTag.caffeine)))
        _compare(
          days,
          PatternRule.caffeineShortNight,
          PatternOutcome.shortNight,
          (d) => d.lateCaffeine,
        ),
    ];
    final findings = _withStatus(compared)..sort(_strongestFirst);

    return PatternReport(
      periodDays: periodDays,
      checkInDays: days.length,
      findings: findings,
    );
  }

  /// Dias do período com check-in, cada um já com as leituras que o cercam.
  static List<_Day> _daysOf({
    required List<MoodEntry> moodEntries,
    required List<SleepRecord> sleepRecords,
    required List<DailyRecoverySnapshot> recoverySnapshots,
    required DateTime today,
    required int periodDays,
  }) {
    final checkIns = <String, List<MoodEntry>>{};
    for (final entry in moodEntries) {
      final back = civilDaysBetween(entry.day, today);
      if (back < 0 || back >= periodDays) continue;
      checkIns.putIfAbsent(civilDayKey(entry.day), () => []).add(entry);
    }

    final nights = <String, SleepRecord>{};
    for (final record in sleepRecords) {
      final key = civilDayKey(record.date);
      final known = nights[key];
      if (known == null || record.totalSleep > known.totalSleep) {
        nights[key] = record;
      }
    }
    final recovery = {
      for (final snap in recoverySnapshots) civilDayKey(snap.date): snap,
    };

    return [
      for (final MapEntry(:key, value: entries) in checkIns.entries)
        _Day(
          date: entries.first.day,
          checkIns: entries,
          isToday: isSameCivilDay(entries.first.day, today),
          nightBefore: nights[key],
          nightAfter: nights[civilDayKey(_nextDay(entries.first.day))],
          recovery: recovery[key],
        ),
    ];
  }

  static DateTime _nextDay(DateTime day) =>
      DateTime(day.year, day.month, day.day + 1);

  /// Conta o resultado nos dias com e sem o fator. [factor] nulo é dia sem a
  /// leitura: não entra em nenhum dos lados.
  static PatternFinding _compare(
    List<_Day> days,
    PatternRule rule,
    PatternOutcome outcome,
    bool? Function(_Day day) factor,
  ) {
    var withHits = 0;
    var withDays = 0;
    var withoutHits = 0;
    var withoutDays = 0;
    for (final day in days) {
      final present = factor(day);
      final hit = _happened(outcome, day);
      if (present == null || hit == null) continue;
      if (present) {
        withDays++;
        if (hit) withHits++;
      } else {
        withoutDays++;
        if (hit) withoutHits++;
      }
    }

    final withFactor = PatternGroup(hits: withHits, days: withDays);
    final withoutFactor = PatternGroup(hits: withoutHits, days: withoutDays);
    final enoughDays =
        withDays + withoutDays >= patternMinDays &&
        withDays >= patternMinGroupDays &&
        withoutDays >= patternMinGroupDays;
    return PatternFinding(
      rule: rule,
      outcome: outcome,
      withFactor: withFactor,
      withoutFactor: withoutFactor,
      status: enoughDays
          ? PatternStatus.noDifference
          : PatternStatus.tooFewDays,
      pValue: enoughDays ? _fisherPValue(withFactor, withoutFactor) : 1,
    );
  }

  /// Dá o status de cada comparação corrigindo pelas outras do período
  /// (Benjamini-Hochberg): o maior p da lista vale por si, o menor precisa
  /// ser tantas vezes menor quantas forem as comparações.
  static List<PatternFinding> _withStatus(List<PatternFinding> compared) {
    final tested = [
      for (final f in compared)
        if (f.status != PatternStatus.tooFewDays) f,
    ]..sort((a, b) => b.pValue.compareTo(a.pValue));

    final corrected = <PatternRule, double>{};
    var q = 1.0;
    for (final (i, f) in tested.indexed) {
      q = math.min(q, f.pValue * tested.length / (tested.length - i));
      corrected[f.rule] = q;
    }
    return [
      for (final f in compared)
        if (corrected[f.rule] case final q?)
          PatternFinding(
            rule: f.rule,
            outcome: f.outcome,
            withFactor: f.withFactor,
            withoutFactor: f.withoutFactor,
            status: _statusOf(_gap(f), q),
            pValue: f.pValue,
          )
        else
          f,
    ];
  }

  static PatternStatus _statusOf(double gap, double qValue) {
    if (gap < patternMinRateGap - _tolerance ||
        qValue > patternEmergingMaxQ + _tolerance) {
      return PatternStatus.noDifference;
    }
    return qValue <= patternConsistentMaxQ + _tolerance
        ? PatternStatus.consistent
        : PatternStatus.emerging;
  }

  /// Teste exato de Fisher, unilateral: a chance de o lado com o fator juntar
  /// estes acertos ou mais se o fator não mudasse nada. Soma logaritmos
  /// porque o produto dos fatoriais de 90 dias estoura o double.
  static double _fisherPValue(PatternGroup a, PatternGroup b) {
    final total = a.days + b.days;
    final hits = a.hits + b.hits;
    final ln = List<double>.filled(total + 1, 0);
    for (var n = 2; n <= total; n++) {
      ln[n] = ln[n - 1] + math.log(n);
    }

    // Os parênteses deixam a conta igual, bit a bit, quando dias com o fator
    // e acertos trocam de lugar; sem isso o empate da ordenação se perde.
    final margins =
        (ln[a.days] + ln[b.days]) + (ln[hits] + ln[total - hits]) - ln[total];
    var p = 0.0;
    for (var x = a.hits; x <= math.min(a.days, hits); x++) {
      p += math.exp(
        margins -
            ln[x] -
            (ln[a.days - x] + ln[hits - x]) -
            ln[b.days - hits + x],
      );
    }
    return math.min(p, 1);
  }

  /// [PatternStatus] vai do mais fraco ao mais forte. Padrões seguem do menor
  /// p para o maior; o resto, de quem tem mais dias comparados.
  static int _strongestFirst(PatternFinding a, PatternFinding b) {
    final byStatus = b.status.index.compareTo(a.status.index);
    if (byStatus != 0) return byStatus;
    if (a.isPattern) {
      final byPValue = a.pValue.compareTo(b.pValue);
      if (byPValue != 0) return byPValue;
      final byGap = _gap(b).compareTo(_gap(a));
      if (byGap != 0) return byGap;
    } else {
      final byDays = b.basedOnDays.compareTo(a.basedOnDays);
      if (byDays != 0) return byDays;
    }
    return a.rule.index.compareTo(b.rule.index);
  }

  static double _gap(PatternFinding f) =>
      f.withFactor.rate - f.withoutFactor.rate;
}

/// Um dia do Lumen com check-in. Vários check-ins contam uma vez.
class _Day {
  _Day({
    required this.date,
    required this.checkIns,
    required this.isToday,
    required this.nightBefore,
    required this.nightAfter,
    required this.recovery,
  });

  final DateTime date;
  final List<MoodEntry> checkIns;
  final bool isToday;
  final SleepRecord? nightBefore;
  final SleepRecord? nightAfter;
  final DailyRecoverySnapshot? recovery;

  /// Passos, exercício e luz do dia só dizem algo com o dia terminado.
  DailyRecoverySnapshot? get finishedRecovery => isToday ? null : recovery;

  late final bool hard = checkIns.any(
    (e) => e.focus == FocusState.paralyzed || e.energy == EnergyLevel.drained,
  );

  late final bool good =
      !hard &&
      checkIns.any((e) => e.focus == FocusState.focused || e.valence >= 4);

  bool marked(IntakeTag tag) => checkIns.any((e) => e.intakeTags.contains(tag));

  /// Cafeína marcada das 14h do dia em diante, inclusive na madrugada antes
  /// de dormir. O fechamento fala do dia inteiro, então não diz a que horas
  /// foi: sem outra marcação à tarde, o dia fica fora da comparação.
  bool? get lateCaffeine {
    final afternoon = DateTime(date.year, date.month, date.day, 14);
    var unknownHour = false;
    for (final entry in checkIns) {
      if (!entry.intakeTags.contains(IntakeTag.caffeine)) continue;
      if (entry.isDayClosing) {
        unknownHour = true;
      } else if (!entry.timestamp.isBefore(afternoon)) {
        return true;
      }
    }
    return unknownHour ? null : false;
  }
}

/// Se o resultado aconteceu no dia, ou `null` sem a leitura da noite seguinte.
bool? _happened(PatternOutcome outcome, _Day day) => switch (outcome) {
  PatternOutcome.hardDay => day.hard,
  PatternOutcome.goodDay => day.good,
  PatternOutcome.lowMood => day.checkIns.any((e) => e.valence <= 2),
  PatternOutcome.overload => day.checkIns.any((e) => e.sensoryOverload),
  PatternOutcome.lowRem => _lowRem(day.nightAfter),
  PatternOutcome.shortNight => day.nightAfter?.hasSleepDeficit,
};

bool? _lowRem(SleepRecord? night) =>
    night == null || !night.hasRemReading ? null : night.hasRemDeficit;

bool? _sleptLate(SleepRecord? night, String? sleepTime) {
  if (night == null) return null;
  final compared = bedtimeNightFor(night.bedtime, sleepTime);
  return compared == null ? null : compared.minutesLate > bedtimeOnPlanMinutes;
}

bool? _loud(DailyRecoverySnapshot? day) =>
    day?.avgEnvironmentalDb == null && day?.avgHeadphoneDb == null
    ? null
    : day!.hasHighNoise;

/// 20 min ou mais de exercício. Relógio com passos e sem exercício gravado é
/// dia sem exercício; sem os dois, não houve leitura.
bool? _exercised(DailyRecoverySnapshot? day) {
  if (day == null || (day.exerciseMinutes == null && day.steps == null)) {
    return null;
  }
  return (day.exerciseMinutes ?? 0) >= 20;
}
