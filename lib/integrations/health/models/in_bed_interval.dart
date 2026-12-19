/// Tempo "Na cama" que o iPhone grava no app Saúde quando o horário de sono
/// do Saúde está ligado. Não é sono medido: o Lumen usa só para saber quando
/// o dia da pessoa terminou e o seguinte começou.
class InBedInterval {
  const InBedInterval({required this.start, required this.end});

  final DateTime start;
  final DateTime end;
}

/// Junta trechos "Na cama" separados por até [gap] (levantou para beber
/// água) num trecho só por noite.
List<InBedInterval> mergeInBedIntervals(
  List<InBedInterval> intervals, {
  Duration gap = const Duration(minutes: 30),
}) {
  final sorted = [
    for (final i in intervals)
      if (i.end.isAfter(i.start)) i,
  ]..sort((a, b) => a.start.compareTo(b.start));
  final merged = <InBedInterval>[];
  for (final interval in sorted) {
    if (merged.isNotEmpty &&
        !interval.start.isAfter(merged.last.end.add(gap))) {
      final last = merged.removeLast();
      merged.add(
        InBedInterval(
          start: last.start,
          end: interval.end.isAfter(last.end) ? interval.end : last.end,
        ),
      );
    } else {
      merged.add(interval);
    }
  }
  return merged;
}
