/// Dia civil local (meia-noite) — sem hora, sem fuso embutido.
DateTime civilDay(DateTime value) =>
    DateTime(value.year, value.month, value.day);

bool isSameCivilDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Chave estável `yyyy-mm-dd` para índices e caches.
String civilDayKey(DateTime value) {
  final day = civilDay(value);
  final y = day.year.toString().padLeft(4, '0');
  final m = day.month.toString().padLeft(2, '0');
  final d = day.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Dias civis de [from] até [to] (negativo se [to] vem antes), sem o erro
/// de uma hora da troca de horário de verão.
int civilDaysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}
