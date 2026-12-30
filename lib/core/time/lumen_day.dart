import 'civil_day.dart';

/// Sono principal lido do app de saúde: onde um dia da pessoa termina
/// ([onset]) e o seguinte começa ([wake]).
class SleepBoundary {
  const SleepBoundary({required this.onset, required this.wake});

  final DateTime onset;
  final DateTime wake;

  Duration get duration => wake.difference(onset);

  Map<String, dynamic> toMap() => {
    'onset': onset.toIso8601String(),
    'wake': wake.toIso8601String(),
  };

  static SleepBoundary? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final onset = DateTime.tryParse(raw['onset'] as String? ?? '');
    final wake = DateTime.tryParse(raw['wake'] as String? ?? '');
    if (onset == null || wake == null || !wake.isAfter(onset)) return null;
    return SleepBoundary(onset: onset, wake: wake);
  }
}

/// Dia do Lumen: o dia da pessoa vai do despertar até ela dormir, a qualquer
/// hora. O que ela registra de madrugada antes de dormir é do dia anterior.
///
/// Se o app de saúde já tem o despertar desta madrugada ([lastSleep]), antes
/// dele o momento é do dia anterior e depois é do novo dia. Sem essa leitura,
/// vale o corte do relógio ([cutoffMinutes]): até ele, a madrugada ainda é do
/// dia anterior.
class LumenDayClock {
  const LumenDayClock({
    this.cutoffMinutes = defaultCutoffMinutes,
    this.lastSleep,
  });

  /// Corte padrão sem ritmo no Perfil: 05:00.
  static const defaultCutoffMinutes = 5 * 60;
  static const minCutoffMinutes = 4 * 60;
  static const maxCutoffMinutes = 7 * 60;

  /// Sono mais curto que isso não separa dois dias (cochilo).
  static const minMainSleep = Duration(hours: 3);

  /// Corte pela hora de acordar do Perfil (HH:mm): 2 h antes, entre 04:00 e
  /// 07:00. Sem hora de acordar, 05:00.
  factory LumenDayClock.fromWakeTime(
    String? wakeTime, {
    SleepBoundary? lastSleep,
  }) {
    return LumenDayClock(
      cutoffMinutes: cutoffForWakeTime(wakeTime),
      lastSleep: lastSleep,
    );
  }

  static int cutoffForWakeTime(String? wakeTime) {
    final match = RegExp(
      r'^([01]\d|2[0-3]):([0-5]\d)$',
    ).firstMatch(wakeTime ?? '');
    if (match == null) return defaultCutoffMinutes;
    final wake = int.parse(match.group(1)!) * 60 + int.parse(match.group(2)!);
    return (wake - 120).clamp(minCutoffMinutes, maxCutoffMinutes);
  }

  /// Minutos depois da meia-noite até os quais a madrugada é do dia anterior.
  final int cutoffMinutes;

  /// Último sono principal lido do app de saúde, quando há.
  final SleepBoundary? lastSleep;

  /// Dia da pessoa a que [moment] pertence (meia-noite do dia civil).
  DateTime dayOf(DateTime moment) {
    final civil = civilDay(moment);
    final sleep = lastSleep;
    if (sleep != null &&
        sleep.duration >= minMainSleep &&
        isSameCivilDay(sleep.wake, moment)) {
      return moment.isBefore(sleep.wake) ? _previous(civil) : civil;
    }
    return isNightClock(moment.hour * 60 + moment.minute)
        ? _previous(civil)
        : civil;
  }

  /// Hora do relógio (minutos depois da meia-noite) que ainda é a noite do
  /// dia anterior. Vale para agenda de relógio, como horário de remédio.
  bool isNightClock(int minutesOfDay) => minutesOfDay < cutoffMinutes;

  /// Dia da pessoa de um horário de agenda, só pelo corte do relógio: a dose
  /// das 00:30 é da noite anterior.
  DateTime scheduleDayOf(DateTime slot) {
    final civil = civilDay(slot);
    return isNightClock(slot.hour * 60 + slot.minute)
        ? _previous(civil)
        : civil;
  }

  /// Início da janela de relógio do dia [day]: o corte daquele dia civil.
  DateTime windowStart(DateTime day) =>
      civilDay(day).add(Duration(minutes: cutoffMinutes));

  /// Fim da janela de relógio do dia [day]: o corte do dia civil seguinte.
  DateTime windowEnd(DateTime day) {
    final next = civilDay(day);
    return DateTime(
      next.year,
      next.month,
      next.day + 1,
    ).add(Duration(minutes: cutoffMinutes));
  }

  static DateTime _previous(DateTime civil) =>
      DateTime(civil.year, civil.month, civil.day - 1);
}
