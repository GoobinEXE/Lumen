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
  bool inRange(DateTime at) => !at.isBefore(start) && at.isBefore(end);
  DateTime civil(DateTime at) => DateTime(at.year, at.month, at.day);
  void mark(DateTime at, AtypicalReason reason) =>
      byDay.putIfAbsent(civil(at), () => <AtypicalReason>{}).add(reason);

  for (final e in checkIns) {
    if (!inRange(e.timestamp)) continue;
    if (e.valence <= 2) mark(e.timestamp, AtypicalReason.lowMood);
    if (e.focus == FocusState.paralyzed) {
      mark(e.timestamp, AtypicalReason.paralyzed);
    }
    if (e.sensoryOverload) mark(e.timestamp, AtypicalReason.sensoryOverload);
  }
  final unstuckCount = <DateTime, int>{};
  for (final s in unstuck) {
    if (!inRange(s.startedAt)) continue;
    final day = civil(s.startedAt);
    unstuckCount[day] = (unstuckCount[day] ?? 0) + 1;
  }
  unstuckCount.forEach((day, count) {
    if (count >= 2) mark(day, AtypicalReason.repeatedUnstuck);
  });
  for (final e in expenses) {
    if (e.status == ExpenseStatus.purchased && inRange(e.createdAt)) {
      mark(e.createdAt, AtypicalReason.expense);
    }
  }
  final days = [
    for (final entry in byDay.entries)
      AtypicalDay(day: entry.key, reasons: entry.value),
  ]..sort((a, b) => b.day.compareTo(a.day));
  return days;
}
