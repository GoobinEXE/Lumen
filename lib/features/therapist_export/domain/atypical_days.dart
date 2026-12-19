import '../../hyperfocus_expenses/domain/hyperfocus_expense.dart';
import '../../routine_mood/domain/mood_entry.dart';
import '../../unstuck_assistant/domain/unstuck_session.dart';

/// Sinal que faz um dia sair da curva (H4, anatomia do dia).
enum AtypicalReason {
  lowMood,
  paralyzed,
  sensoryOverload,
  repeatedUnstuck,
  expense,
}

class AtypicalDay {
  const AtypicalDay({required this.day, required this.reasons});

  final DateTime day;
  final Set<AtypicalReason> reasons;
}

/// Dias do período com humor 1–2, foco paralisado, sobrecarga sensorial,
/// Des-Trava aberto duas vezes ou mais, ou gasto de hiperfoco. Mais recente
/// primeiro.
List<AtypicalDay> findAtypicalDays({
  required DateTime start,
  required DateTime end,
  List<MoodEntry> checkIns = const [],
  List<UnstuckSession> unstuck = const [],
  List<HyperfocusExpense> expenses = const [],
}) {
  final byDay = <DateTime, Set<AtypicalReason>>{};
  // Agrupa pelo dia do Lumen: um check-in à 1h antes de dormir conta no dia
  // que a pessoa ainda estava vivendo.
  bool inRange(DateTime day) => !day.isBefore(start) && day.isBefore(end);
  void mark(DateTime day, AtypicalReason reason) =>
      byDay.putIfAbsent(day, () => <AtypicalReason>{}).add(reason);

  for (final e in checkIns) {
    if (!inRange(e.day)) continue;
    if (e.valence <= 2) mark(e.day, AtypicalReason.lowMood);
    if (e.focus == FocusState.paralyzed) {
      mark(e.day, AtypicalReason.paralyzed);
    }
    if (e.sensoryOverload) mark(e.day, AtypicalReason.sensoryOverload);
  }
  final unstuckCount = <DateTime, int>{};
  for (final s in unstuck) {
    if (!inRange(s.day)) continue;
    unstuckCount[s.day] = (unstuckCount[s.day] ?? 0) + 1;
  }
  unstuckCount.forEach((day, count) {
    if (count >= 2) mark(day, AtypicalReason.repeatedUnstuck);
  });
  for (final e in expenses) {
    if (e.status == ExpenseStatus.purchased && inRange(e.day)) {
      mark(e.day, AtypicalReason.expense);
    }
  }
  final days = [
    for (final entry in byDay.entries)
      AtypicalDay(day: entry.key, reasons: entry.value),
  ]..sort((a, b) => b.day.compareTo(a.day));
  return days;
}
