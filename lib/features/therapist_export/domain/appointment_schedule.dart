import '../../../core/notifications/reminder_level.dart';

/// Como a consulta se repete. [none] é a consulta avulsa (exame, retorno).
enum AppointmentRepeat {
  none('none'),
  daily('daily'),
  weekly('weekly'),
  biweekly('biweekly'),
  monthly('monthly');

  const AppointmentRepeat(this.code);

  final String code;

  bool get recurring => this != AppointmentRepeat.none;

  static AppointmentRepeat fromCode(String? code) {
    for (final value in AppointmentRepeat.values) {
      if (value.code == code) return value;
    }
    return AppointmentRepeat.none;
  }
}

/// Antecedências oferecidas no aviso do dia, em minutos.
const appointmentLeadOptions = <int>[15, 30, 60, 120];

/// Avisos de uma consulta: véspera e antecedência no dia.
class AppointmentReminder {
  const AppointmentReminder({
    required this.dayBefore,
    required this.minutesBefore,
    required this.level,
  });

  /// Consulta avulsa: véspera e meia hora antes.
  static const AppointmentReminder oneOff = AppointmentReminder(
    dayBefore: true,
    minutesBefore: 30,
    level: ReminderLevel.highlighted,
  );

  /// Consulta fixa: só 15 minutos antes, a rotina já é conhecida.
  static const AppointmentReminder recurring = AppointmentReminder(
    dayBefore: false,
    minutesBefore: 15,
    level: ReminderLevel.highlighted,
  );

  static AppointmentReminder defaultsFor(AppointmentRepeat repeat) =>
      repeat.recurring ? recurring : oneOff;

  /// Aviso 24 h antes, na mesma hora da consulta.
  final bool dayBefore;

  /// Aviso no dia; 0 = sem aviso no dia.
  final int minutesBefore;
  final ReminderLevel level;

  bool get hasAnyAlert => dayBefore || minutesBefore > 0;

  AppointmentReminder copyWith({
    bool? dayBefore,
    int? minutesBefore,
    ReminderLevel? level,
  }) {
    return AppointmentReminder(
      dayBefore: dayBefore ?? this.dayBefore,
      minutesBefore: minutesBefore ?? this.minutesBefore,
      level: level ?? this.level,
    );
  }

  Map<String, dynamic> toMap() => {
    'dayBefore': dayBefore,
    'minutesBefore': minutesBefore,
    'level': level.storageKey,
  };

  static AppointmentReminder fromMap(
    Object? raw, {
    required AppointmentRepeat repeat,
  }) {
    final fallback = defaultsFor(repeat);
    if (raw is! Map) return fallback;
    final minutes = raw['minutesBefore'];
    return AppointmentReminder(
      dayBefore: raw['dayBefore'] is bool
          ? raw['dayBefore'] as bool
          : fallback.dayBefore,
      minutesBefore: minutes is int && minutes >= 0
          ? minutes
          : fallback.minutesBefore,
      level: ReminderLevel.fromStorage(
        raw['level'] as String?,
        fallback: fallback.level,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppointmentReminder &&
      other.dayBefore == dayBefore &&
      other.minutesBefore == minutesBefore &&
      other.level == level;

  @override
  int get hashCode => Object.hash(dayBefore, minutesBefore, level);
}

/// Ocorrências da consulta a partir de [now] (inclusive), em ordem.
///
/// [anchor] é a primeira consulta marcada; a repetição segue a hora dela.
/// Mensal cai no mesmo dia do mês, ou no último dia quando o mês é curto.
List<DateTime> appointmentOccurrences({
  required DateTime anchor,
  required AppointmentRepeat repeat,
  required DateTime now,
  int count = 2,
}) {
  if (count <= 0) return const [];
  if (!repeat.recurring) {
    return anchor.isBefore(now) ? const [] : [anchor];
  }
  final result = <DateTime>[];
  var index = _firstIndexFrom(anchor, repeat, now);
  // Mensal pode pular um índice ao ajustar o dia; o laço garante a ordem.
  while (result.length < count) {
    final at = _occurrenceAt(anchor, repeat, index);
    if (!at.isBefore(now)) result.add(at);
    index++;
  }
  return result;
}

/// Próxima ocorrência a partir de [now], ou `null` (avulsa que já passou).
DateTime? nextAppointmentOccurrence({
  required DateTime anchor,
  required AppointmentRepeat repeat,
  required DateTime now,
}) {
  final list = appointmentOccurrences(
    anchor: anchor,
    repeat: repeat,
    now: now,
    count: 1,
  );
  return list.isEmpty ? null : list.first;
}

int _firstIndexFrom(DateTime anchor, AppointmentRepeat repeat, DateTime now) {
  if (!now.isAfter(anchor)) return 0;
  switch (repeat) {
    case AppointmentRepeat.none:
      return 0;
    case AppointmentRepeat.daily:
      return _civilDaysBetween(anchor, now);
    case AppointmentRepeat.weekly:
      return _civilDaysBetween(anchor, now) ~/ 7;
    case AppointmentRepeat.biweekly:
      return _civilDaysBetween(anchor, now) ~/ 14;
    case AppointmentRepeat.monthly:
      final months = (now.year - anchor.year) * 12 + now.month - anchor.month;
      return months <= 0 ? 0 : months - 1;
  }
}

/// Dias civis entre as duas datas, sem contar horário de verão.
int _civilDaysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

DateTime _occurrenceAt(DateTime anchor, AppointmentRepeat repeat, int index) {
  switch (repeat) {
    case AppointmentRepeat.none:
      return anchor;
    case AppointmentRepeat.daily:
      return _sameTime(anchor, anchor.day + index, anchor.month, anchor.year);
    case AppointmentRepeat.weekly:
      return _sameTime(
        anchor,
        anchor.day + index * 7,
        anchor.month,
        anchor.year,
      );
    case AppointmentRepeat.biweekly:
      return _sameTime(
        anchor,
        anchor.day + index * 14,
        anchor.month,
        anchor.year,
      );
    case AppointmentRepeat.monthly:
      final monthIndex = anchor.month - 1 + index;
      final year = anchor.year + monthIndex ~/ 12;
      final month = monthIndex % 12 + 1;
      final lastDay = DateTime(year, month + 1, 0).day;
      final day = anchor.day > lastDay ? lastDay : anchor.day;
      return _sameTime(anchor, day, month, year);
  }
}

DateTime _sameTime(DateTime anchor, int day, int month, int year) =>
    DateTime(year, month, day, anchor.hour, anchor.minute);

enum AppointmentAlertKind { dayBefore, sameDay }

/// Um aviso planejado para uma ocorrência da consulta.
class AppointmentAlert {
  const AppointmentAlert({
    required this.kind,
    required this.appointment,
    required this.fireAt,
  });

  final AppointmentAlertKind kind;
  final DateTime appointment;
  final DateTime fireAt;
}

/// Avisos futuros das próximas [occurrences] consultas.
///
/// Aviso que já passou fica de fora; o da véspera também sai quando cairia
/// depois do aviso do dia (consulta marcada em cima da hora).
List<AppointmentAlert> appointmentAlerts({
  required DateTime anchor,
  required AppointmentRepeat repeat,
  required AppointmentReminder reminder,
  required DateTime now,
  int occurrences = 2,
}) {
  if (!reminder.hasAnyAlert) return const [];
  final alerts = <AppointmentAlert>[];
  for (final at in appointmentOccurrences(
    anchor: anchor,
    repeat: repeat,
    now: now,
    count: occurrences,
  )) {
    if (reminder.dayBefore) {
      final fire = DateTime(at.year, at.month, at.day - 1, at.hour, at.minute);
      if (fire.isAfter(now)) {
        alerts.add(
          AppointmentAlert(
            kind: AppointmentAlertKind.dayBefore,
            appointment: at,
            fireAt: fire,
          ),
        );
      }
    }
    if (reminder.minutesBefore > 0) {
      final fire = at.subtract(Duration(minutes: reminder.minutesBefore));
      if (fire.isAfter(now)) {
        alerts.add(
          AppointmentAlert(
            kind: AppointmentAlertKind.sameDay,
            appointment: at,
            fireAt: fire,
          ),
        );
      }
    }
  }
  alerts.sort((a, b) => a.fireAt.compareTo(b.fireAt));
  return alerts;
}
