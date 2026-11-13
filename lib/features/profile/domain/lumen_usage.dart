/// Resumo neutro de uso: desde quando há registro e quantos dias têm algum.
/// Sem meta, sem sequência e sem comparação.
class LumenUsage {
  const LumenUsage({required this.firstDay, required this.daysWithEntries});

  final DateTime firstDay;
  final int daysWithEntries;

  /// Null quando ainda não há nenhum dia com registro.
  static LumenUsage? fromDays(Iterable<DateTime> days) {
    final civil = {for (final d in days) DateTime(d.year, d.month, d.day)};
    if (civil.isEmpty) return null;
    final first = civil.reduce((a, b) => a.isBefore(b) ? a : b);
    return LumenUsage(firstDay: first, daysWithEntries: civil.length);
  }
}
