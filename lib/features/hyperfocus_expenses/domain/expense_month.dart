import 'hyperfocus_expense.dart';

/// Compra mais recente primeiro. No mesmo dia, as sem hora vêm antes, como na
/// linha do dia.
int compareExpensesRecentFirst(HyperfocusExpense a, HyperfocusExpense b) {
  final byDay = b.day.compareTo(a.day);
  if (byDay != 0) return byDay;
  final atA = a.occurredAt;
  final atB = b.occurredAt;
  if ((atA == null) != (atB == null)) return atA == null ? -1 : 1;
  if (atA != null && atB != null) {
    final byTime = atB.compareTo(atA);
    if (byTime != 0) return byTime;
  }
  return b.createdAt.compareTo(a.createdAt);
}

/// Gastos de um dia, na ordem da lista.
class ExpenseDayGroup {
  const ExpenseDayGroup({required this.day, required this.expenses});

  final DateTime day;
  final List<HyperfocusExpense> expenses;

  double get total => expenses.fold(0, (sum, e) => sum + e.estimatedCost);
}

/// Total de um trecho do mês (dias [firstDay] a [lastDay]).
class ExpenseWeek {
  const ExpenseWeek({
    required this.firstDay,
    required this.lastDay,
    required this.total,
  });

  final int firstDay;
  final int lastDay;
  final double total;
}

/// Um mês da tela de gastos impulsivos, com o anterior para comparar.
class ExpenseMonthView {
  const ExpenseMonthView({
    required this.month,
    required this.total,
    required this.previousMonth,
    required this.previousTotal,
    required this.previousThroughDay,
    required this.previousToDate,
    required this.weeks,
    required this.days,
  });

  /// Dia 1 do mês mostrado.
  final DateTime month;
  final double total;
  final DateTime previousMonth;
  final double previousTotal;

  /// Até que dia do mês anterior vale [previousToDate]. Nulo quando o mês
  /// mostrado já acabou e os dois totais são de mês inteiro.
  final int? previousThroughDay;

  /// Total do mês anterior até o mesmo dia de hoje, para não comparar um mês
  /// em andamento com um mês inteiro.
  final double previousToDate;
  final List<ExpenseWeek> weeks;
  final List<ExpenseDayGroup> days;

  bool get isEmpty => days.isEmpty;
}

ExpenseMonthView buildExpenseMonth(
  List<HyperfocusExpense> all,
  DateTime month, {
  required DateTime today,
}) {
  final first = DateTime(month.year, month.month);
  final previous = DateTime(month.year, month.month - 1);
  final ongoing = first.year == today.year && first.month == today.month;
  final previousLength = _daysIn(previous);
  final throughDay = today.day < previousLength ? today.day : previousLength;

  final byDay = <DateTime, List<HyperfocusExpense>>{};
  final sorted = [
    for (final e in all)
      if (e.countsInMonth(first)) e,
  ]..sort(compareExpensesRecentFirst);
  for (final e in sorted) {
    byDay.putIfAbsent(e.day, () => []).add(e);
  }

  final length = _daysIn(first);
  return ExpenseMonthView(
    month: first,
    total: expensesTotalForMonth(all, first),
    previousMonth: previous,
    previousTotal: expensesTotalForMonth(all, previous),
    previousThroughDay: ongoing ? throughDay : null,
    previousToDate: expensesTotalForMonth(
      all,
      previous,
      throughDay: ongoing ? throughDay : null,
    ),
    weeks: [
      for (var start = 1; start <= length; start += 7)
        ExpenseWeek(
          firstDay: start,
          lastDay: start + 6 < length ? start + 6 : length,
          total: sorted
              .where((e) => e.day.day >= start && e.day.day < start + 7)
              .fold(0, (sum, e) => sum + e.estimatedCost),
        ),
    ],
    days: [
      for (final entry in byDay.entries)
        ExpenseDayGroup(day: entry.key, expenses: entry.value),
    ],
  );
}

/// Primeiro e último mês com setas: do gasto mais antigo até o mês atual.
({DateTime first, DateTime last}) expenseMonthRange(
  List<HyperfocusExpense> all,
  DateTime today,
) {
  var first = DateTime(today.year, today.month);
  var last = first;
  for (final e in all) {
    if (e.status != ExpenseStatus.purchased) continue;
    final month = DateTime(e.day.year, e.day.month);
    if (month.isBefore(first)) first = month;
    if (month.isAfter(last)) last = month;
  }
  return (first: first, last: last);
}

int _daysIn(DateTime month) => DateTime(month.year, month.month + 1, 0).day;
