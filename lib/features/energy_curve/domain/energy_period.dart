import 'package:noa/core/time/civil_day.dart';

enum EnergyPeriodKind { day, week, month, custom }

/// Intervalo mostrado em Energia e foco, em dias do Lumen, com [start] e
/// [end] incluídos. As contas usam o calendário, não 24 h, para a troca do
/// horário de verão não pular nem repetir dia.
class EnergyPeriod {
  const EnergyPeriod._(this.kind, this.start, this.end, this.firstWeekday);

  factory EnergyPeriod.day(DateTime day) {
    final start = civilDay(day);
    return EnergyPeriod._(EnergyPeriodKind.day, start, start, DateTime.monday);
  }

  /// Semana do calendário que contém [day]. [firstWeekday] vai de 1 (segunda)
  /// a 7 (domingo).
  factory EnergyPeriod.week(
    DateTime day, {
    int firstWeekday = DateTime.monday,
  }) {
    final back = (day.weekday - firstWeekday) % 7;
    final start = DateTime(day.year, day.month, day.day - back);
    return EnergyPeriod._(
      EnergyPeriodKind.week,
      start,
      addDays(start, 6),
      firstWeekday,
    );
  }

  factory EnergyPeriod.month(DateTime day) => EnergyPeriod._(
    EnergyPeriodKind.month,
    DateTime(day.year, day.month),
    DateTime(day.year, day.month + 1, 0),
    DateTime.monday,
  );

  /// Intervalo escolhido. Datas trocadas são postas em ordem e o que passa de
  /// [maxCustomDays] é cortado no começo.
  factory EnergyPeriod.custom(DateTime from, DateTime to) {
    var start = civilDay(from);
    var end = civilDay(to);
    if (end.isBefore(start)) (start, end) = (end, start);
    if (civilDaysBetween(start, end) >= maxCustomDays) {
      start = addDays(end, 1 - maxCustomDays);
    }
    return EnergyPeriod._(EnergyPeriodKind.custom, start, end, DateTime.monday);
  }

  static const maxCustomDays = 90;

  static DateTime addDays(DateTime day, int days) =>
      DateTime(day.year, day.month, day.day + days);

  final EnergyPeriodKind kind;
  final DateTime start;
  final DateTime end;
  final int firstWeekday;

  int get length => civilDaysBetween(start, end) + 1;

  List<DateTime> get days => [
    for (var i = 0; i < length; i++) addDays(start, i),
  ];

  bool contains(DateTime day) {
    final civil = civilDay(day);
    return !civil.isBefore(start) && !civil.isAfter(end);
  }

  /// Período anterior do mesmo tipo: o mês anterior inteiro, com os dias que
  /// ele tiver, ou o mesmo número de dias logo antes.
  EnergyPeriod get previous => _shifted(-1);

  bool canGoNext(DateTime today) => end.isBefore(civilDay(today));

  /// Período seguinte, ou este mesmo quando ele já chega a hoje. O intervalo
  /// escolhido que passaria de hoje termina hoje, com o mesmo tamanho.
  EnergyPeriod next(DateTime today) {
    if (!canGoNext(today)) return this;
    final shifted = _shifted(1);
    final last = civilDay(today);
    if (kind == EnergyPeriodKind.custom && shifted.end.isAfter(last)) {
      return EnergyPeriod.custom(addDays(last, 1 - length), last);
    }
    return shifted;
  }

  EnergyPeriod _shifted(int step) => switch (kind) {
    EnergyPeriodKind.day => EnergyPeriod.day(addDays(start, step)),
    EnergyPeriodKind.week => EnergyPeriod.week(
      addDays(start, 7 * step),
      firstWeekday: firstWeekday,
    ),
    EnergyPeriodKind.month => EnergyPeriod.month(
      DateTime(start.year, start.month + step),
    ),
    EnergyPeriodKind.custom => EnergyPeriod.custom(
      addDays(start, length * step),
      addDays(end, length * step),
    ),
  };

  @override
  bool operator ==(Object other) =>
      other is EnergyPeriod &&
      other.kind == kind &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode => Object.hash(kind, start, end);
}
