import '../../../core/time/civil_day.dart';
import '../../../core/time/lumen_day.dart';

/// Dia do Lumen e momento de uma compra.
typedef ExpenseMoment = ({DateTime day, DateTime at});

/// Junta o dia do Lumen escolhido ([day]) com a hora do relógio
/// ([minutesOfDay]). Compra às 00:40 da noite de sexta é do sábado no
/// calendário e da sexta no Lumen.
///
/// Uma madrugada que já passou e veio antes de [day] começar volta no dia
/// anterior, que é onde o Lumen a conta. Hora que ainda não chegou volta nula.
ExpenseMoment? resolveExpenseMoment({
  required LumenDayClock clock,
  required DateTime day,
  required int minutesOfDay,
  required DateTime now,
}) {
  DateTime at(int offset) => DateTime(
    day.year,
    day.month,
    day.day + offset,
    minutesOfDay ~/ 60,
    minutesOfDay % 60,
  );
  final target = civilDay(day);
  for (final moment in [at(0), at(1)]) {
    if (!moment.isAfter(now) && clock.dayOf(moment) == target) {
      return (day: target, at: moment);
    }
  }
  final same = at(0);
  return same.isAfter(now) ? null : (day: clock.dayOf(same), at: same);
}
