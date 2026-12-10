import 'dart:math';

import '../../../core/notifications/reminder_level.dart';

/// Lembretes de check-in ao longo do dia: horários fixos (almoço, jantar)
/// e alguns sorteados dentro da janela em que a pessoa está acordada.
class CheckInReminderSettings {
  const CheckInReminderSettings({
    this.enabled = false,
    this.fixedTimes = defaultFixedTimes,
    this.randomPerDay = 2,
    this.level = ReminderLevel.notification,
  });

  static const defaultFixedTimes = <String>['12:30', '19:30'];
  static const maxRandomPerDay = 3;
  static const maxFixedTimes = 6;

  final bool enabled;

  /// HH:mm, em ordem.
  final List<String> fixedTimes;

  /// Quantos horários sorteados por dia, 0 a [maxRandomPerDay].
  final int randomPerDay;
  final ReminderLevel level;

  CheckInReminderSettings copyWith({
    bool? enabled,
    List<String>? fixedTimes,
    int? randomPerDay,
    ReminderLevel? level,
  }) {
    return CheckInReminderSettings(
      enabled: enabled ?? this.enabled,
      fixedTimes: fixedTimes ?? this.fixedTimes,
      randomPerDay: randomPerDay ?? this.randomPerDay,
      level: level ?? this.level,
    );
  }

  Map<String, dynamic> toMap() => {
    'enabled': enabled,
    'fixedTimes': fixedTimes,
    'randomPerDay': randomPerDay,
    'level': level.storageKey,
  };

  factory CheckInReminderSettings.fromMap(Map<String, dynamic> map) {
    final times = <String>[
      for (final raw in map['fixedTimes'] as List<dynamic>? ?? const [])
        if (raw is String && parseHhMm(raw) != null) raw,
    ]..sort();
    final random = map['randomPerDay'];
    return CheckInReminderSettings(
      enabled: map['enabled'] == true,
      fixedTimes: map.containsKey('fixedTimes') ? times : defaultFixedTimes,
      randomPerDay: random is int ? random.clamp(0, maxRandomPerDay) : 2,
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

/// Horários de lembrete de [day], em ordem.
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
  if (!settings.enabled) return const [];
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
