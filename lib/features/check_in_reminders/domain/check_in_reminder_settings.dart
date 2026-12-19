import 'dart:math';

import '../../../core/notifications/reminder_level.dart';

/// Como os lembretes de check-in chegam.
enum CheckInReminderMode {
  /// Horários fixos e sorteados ao longo do dia, mais o fechamento.
  throughoutDay,

  /// Só o fechamento, um aviso por dia.
  oncePerDay,
}

/// Quando chega o aviso do check-in que fecha o dia (docs/DIA_E_SONO.md, D8).
enum DayClosingPreset {
  /// 30 min depois da hora de acordar do Perfil, para fechar o dia anterior.
  onWaking,

  /// 20:30.
  afterDinner,

  /// 30 min antes da hora de dormir do Perfil.
  beforeBed,

  /// Horário escolhido pela pessoa ([CheckInReminderSettings.closingTime]).
  custom,
}

/// Lembretes de check-in: ao longo do dia (horários fixos, como almoço e
/// jantar, e alguns sorteados enquanto a pessoa está acordada) ou uma vez
/// por dia. Nos dois modos há o aviso do check-in que fecha o dia.
class CheckInReminderSettings {
  const CheckInReminderSettings({
    this.enabled = false,
    this.mode = CheckInReminderMode.throughoutDay,
    this.fixedTimes = defaultFixedTimes,
    this.randomPerDay = 2,
    this.closingPreset = DayClosingPreset.beforeBed,
    this.closingTime = defaultClosingTime,
    this.level = ReminderLevel.notification,
  });

  static const defaultFixedTimes = <String>['12:30', '19:30'];
  static const defaultClosingTime = '21:30';
  static const maxRandomPerDay = 3;
  static const maxFixedTimes = 6;

  final bool enabled;
  final CheckInReminderMode mode;

  /// Quando chega o aviso de fechamento.
  final DayClosingPreset closingPreset;

  /// HH:mm do fechamento em [DayClosingPreset.custom]. Antes do meio-dia, o
  /// aviso fecha o dia anterior (madrugada ou manhã seguinte).
  final String closingTime;

  /// HH:mm, em ordem.
  final List<String> fixedTimes;

  /// Quantos horários sorteados por dia, 0 a [maxRandomPerDay].
  final int randomPerDay;
  final ReminderLevel level;

  CheckInReminderSettings copyWith({
    bool? enabled,
    CheckInReminderMode? mode,
    List<String>? fixedTimes,
    int? randomPerDay,
    DayClosingPreset? closingPreset,
    String? closingTime,
    ReminderLevel? level,
  }) {
    return CheckInReminderSettings(
      enabled: enabled ?? this.enabled,
      mode: mode ?? this.mode,
      fixedTimes: fixedTimes ?? this.fixedTimes,
      randomPerDay: randomPerDay ?? this.randomPerDay,
      closingPreset: closingPreset ?? this.closingPreset,
      closingTime: closingTime ?? this.closingTime,
      level: level ?? this.level,
    );
  }

  Map<String, dynamic> toMap() => {
    'enabled': enabled,
    'mode': mode.name,
    'fixedTimes': fixedTimes,
    'randomPerDay': randomPerDay,
    'closingPreset': closingPreset.name,
    'closingTime': closingTime,
    'level': level.storageKey,
  };

  factory CheckInReminderSettings.fromMap(Map<String, dynamic> map) {
    final times = <String>[
      for (final raw in map['fixedTimes'] as List<dynamic>? ?? const [])
        if (raw is String && parseHhMm(raw) != null) raw,
    ]..sort();
    final random = map['randomPerDay'];
    final closingTime = map['closingTime'] as String?;
    return CheckInReminderSettings(
      enabled: map['enabled'] == true,
      // JSON de antes dos modos: ao longo do dia, fechamento antes de dormir.
      mode: CheckInReminderMode.values.firstWhere(
        (m) => m.name == map['mode'],
        orElse: () => CheckInReminderMode.throughoutDay,
      ),
      fixedTimes: map.containsKey('fixedTimes') ? times : defaultFixedTimes,
      randomPerDay: random is int ? random.clamp(0, maxRandomPerDay) : 2,
      closingPreset: DayClosingPreset.values.firstWhere(
        (p) => p.name == map['closingPreset'],
        orElse: () => DayClosingPreset.beforeBed,
      ),
      closingTime: parseHhMm(closingTime) != null
          ? closingTime!
          : defaultClosingTime,
      level: ReminderLevel.fromStorage(map['level'] as String?),
    );
  }
}

/// Hora e minuto de "HH:mm", ou `null`.
(int, int)? parseHhMm(String? value) {
  if (value == null) return null;
  final match = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch(value);
  if (match == null) return null;
  return (int.parse(match.group(1)!), int.parse(match.group(2)!));
}

String formatHhMm(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

/// Distância mínima entre dois lembretes do mesmo dia.
const checkInReminderGap = Duration(minutes: 60);

/// Horários de lembrete ao longo de [day], em ordem. Vazio no modo uma vez
/// por dia, que só tem o fechamento ([dayClosingReminderAt]).
///
/// Os fixos entram sempre. Os sorteados caem entre 30 min depois de acordar
/// e 1 h antes de dormir ([wakeTime] / [sleepTime], HH:mm do ritmo do
/// Perfil); sem ritmo, entre 09:00 e 21:00. Dormir depois da meia-noite
/// fecha a janela às 23:00. Cada sorteado fica a 1 h ou mais dos outros; o
/// sorteio usa a data como semente, então o mesmo dia dá os mesmos horários
/// a cada replanejamento.
List<DateTime> checkInReminderTimes({
  required CheckInReminderSettings settings,
  required DateTime day,
  String? wakeTime,
  String? sleepTime,
}) {
  if (!settings.enabled || settings.mode != CheckInReminderMode.throughoutDay) {
    return const [];
  }
  final base = DateTime(day.year, day.month, day.day);
  final chosen = <DateTime>[];
  for (final raw in settings.fixedTimes) {
    final parsed = parseHhMm(raw);
    if (parsed == null) continue;
    final at = base.add(Duration(hours: parsed.$1, minutes: parsed.$2));
    if (!chosen.contains(at)) chosen.add(at);
  }

  var (startMin, endMin) = _window(wakeTime, sleepTime);
  if (endMin - startMin < 60) (startMin, endMin) = (9 * 60, 21 * 60);
  final random = Random(day.year * 10000 + day.month * 100 + day.day);
  final slots = (endMin - startMin) ~/ 5;
  var picked = 0;
  for (
    var attempt = 0;
    attempt < 60 && picked < settings.randomPerDay;
    attempt++
  ) {
    final minutes = startMin + random.nextInt(slots + 1) * 5;
    final at = base.add(Duration(minutes: minutes));
    final farEnough = chosen.every(
      (other) => at.difference(other).abs() >= checkInReminderGap,
    );
    if (!farEnough) continue;
    chosen.add(at);
    picked++;
  }
  chosen.sort();
  return chosen;
}

(int, int) _window(String? wakeTime, String? sleepTime) {
  final wake = parseHhMm(wakeTime);
  final sleep = parseHhMm(sleepTime);
  final start = wake == null ? 9 * 60 : wake.$1 * 60 + wake.$2 + 30;
  var end = 21 * 60;
  if (sleep != null) {
    final sleepMin = sleep.$1 * 60 + sleep.$2;
    // Dormir de madrugada (antes de acordar): a janela vai até 23:00.
    end = sleepMin <= start ? 23 * 60 : sleepMin - 60;
  }
  return (start, end);
}

/// Hora de dormir sem ritmo no Perfil.
const defaultSleepTime = '23:00';

/// Hora de acordar sem ritmo no Perfil.
const defaultWakeTime = '07:00';

/// Quando chega o aviso do check-in que fecha o dia [day] do Lumen.
///
/// Antes de dormir: 30 min antes da hora de dormir do Perfil; dormir depois
/// da meia-noite leva o aviso para a madrugada, ainda no mesmo dia do
/// Lumen. Ao acordar: 30 min depois da hora de acordar, na manhã seguinte.
/// Horário escolhido antes do meio-dia também cai no dia seguinte.
DateTime dayClosingReminderAt({
  required CheckInReminderSettings settings,
  required DateTime day,
  String? wakeTime,
  String? sleepTime,
}) {
  final base = DateTime(day.year, day.month, day.day);
  DateTime at(int minutes) => base.add(Duration(minutes: minutes));
  int minutesOf(String? hhmm, String fallback) {
    final parsed = parseHhMm(hhmm) ?? parseHhMm(fallback)!;
    return parsed.$1 * 60 + parsed.$2;
  }

  // Horário antes do meio-dia é da madrugada ou da manhã seguinte.
  int afterMidnight(int minutes) =>
      minutes < 12 * 60 ? minutes + 24 * 60 : minutes;

  return switch (settings.closingPreset) {
    DayClosingPreset.onWaking => at(
      24 * 60 + minutesOf(wakeTime, defaultWakeTime) + 30,
    ),
    DayClosingPreset.afterDinner => at(20 * 60 + 30),
    DayClosingPreset.beforeBed => at(
      afterMidnight(minutesOf(sleepTime, defaultSleepTime)) - 30,
    ),
    DayClosingPreset.custom => at(
      afterMidnight(
        minutesOf(
          settings.closingTime,
          CheckInReminderSettings.defaultClosingTime,
        ),
      ),
    ),
  };
}

/// O aviso de fechamento chega de manhã, no dia seguinte ao que ele fecha:
/// "Ao acordar" ou horário escolhido entre 05:00 e o meio-dia.
bool closingIsNextMorning(CheckInReminderSettings settings) {
  return switch (settings.closingPreset) {
    DayClosingPreset.onWaking => true,
    DayClosingPreset.custom => () {
      final parsed = parseHhMm(settings.closingTime);
      if (parsed == null) return false;
      return parsed.$1 >= 5 && parsed.$1 < 12;
    }(),
    _ => false,
  };
}
