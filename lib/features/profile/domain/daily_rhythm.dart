/// Ritmo habitual da pessoa: quando costuma acordar e dormir e quais dias
/// são de trabalho ou estudo. Base para a curva do dia e para insights.
class DailyRhythm {
  const DailyRhythm({this.wakeTime, this.sleepTime, this.workDays = const []});

  static const DailyRhythm empty = DailyRhythm();

  /// HH:mm, 24 h.
  final String? wakeTime;

  /// HH:mm, 24 h.
  final String? sleepTime;

  /// Dias de trabalho ou estudo, 1 (segunda) a 7 (domingo), em ordem.
  final List<int> workDays;

  bool get isEmpty => wakeTime == null && sleepTime == null && workDays.isEmpty;

  static final RegExp _hhmm = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

  static bool isValidTime(String? value) =>
      value != null && _hhmm.hasMatch(value);

  static String formatTime(int hour, int minute) =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  /// Hora e minuto de um HH:mm válido.
  static (int, int)? parseTime(String? value) {
    if (!isValidTime(value)) return null;
    final parts = value!.split(':');
    return (int.parse(parts[0]), int.parse(parts[1]));
  }

  /// Minutos de sono planejados entre dormir e acordar, cruzando a meia-noite.
  int? get plannedSleepMinutes {
    final sleep = parseTime(sleepTime);
    final wake = parseTime(wakeTime);
    if (sleep == null || wake == null) return null;
    final start = sleep.$1 * 60 + sleep.$2;
    final end = wake.$1 * 60 + wake.$2;
    final diff = (end - start) % (24 * 60);
    return diff == 0 ? null : diff;
  }

  static List<int> normalizeDays(Iterable<int> days) {
    final set = days.where((d) => d >= 1 && d <= 7).toSet().toList()..sort();
    return List.unmodifiable(set);
  }

  DailyRhythm copyWith({
    String? wakeTime,
    String? sleepTime,
    List<int>? workDays,
    bool clearWakeTime = false,
    bool clearSleepTime = false,
  }) {
    return DailyRhythm(
      wakeTime: clearWakeTime ? null : (wakeTime ?? this.wakeTime),
      sleepTime: clearSleepTime ? null : (sleepTime ?? this.sleepTime),
      workDays: workDays == null ? this.workDays : normalizeDays(workDays),
    );
  }

  Map<String, dynamic> toMap() => {
    'wakeTime': wakeTime,
    'sleepTime': sleepTime,
    'workDays': workDays,
  };

  factory DailyRhythm.fromMap(Object? raw) {
    if (raw is! Map) return empty;
    final map = Map<String, dynamic>.from(raw);
    String? time(Object? v) => v is String && isValidTime(v) ? v : null;
    final days = (map['workDays'] as List?)?.whereType<num>().map(
      (n) => n.toInt(),
    );
    return DailyRhythm(
      wakeTime: time(map['wakeTime']),
      sleepTime: time(map['sleepTime']),
      workDays: normalizeDays(days ?? const []),
    );
  }
}
