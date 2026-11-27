/// Amostra de frequência cardíaca lida do app de saúde (bpm).
class HeartRateSample {
  const HeartRateSample({required this.at, required this.bpm});

  final DateTime at;
  final double bpm;
}

/// Resumo da FC numa janela (J3: depois da dose). Sem amostra, nulo.
class HeartRateSummary {
  const HeartRateSummary({
    required this.maxBpm,
    required this.averageBpm,
    required this.samples,
    required this.maxAt,
  });

  final double maxBpm;
  final double averageBpm;
  final int samples;
  final DateTime maxAt;

  static HeartRateSummary? of(
    List<HeartRateSample> all,
    DateTime start,
    DateTime end,
  ) {
    HeartRateSample? top;
    var sum = 0.0;
    var count = 0;
    for (final s in all) {
      if (s.at.isBefore(start) || s.at.isAfter(end)) continue;
      if (s.bpm <= 0) continue;
      sum += s.bpm;
      count++;
      if (top == null || s.bpm > top.bpm) top = s;
    }
    if (top == null) return null;
    return HeartRateSummary(
      maxBpm: top.bpm,
      averageBpm: sum / count,
      samples: count,
      maxAt: top.at,
    );
  }

  /// Pico: máxima 40 bpm ou mais acima da FC de repouso. Sem repouso, não
  /// marca pico (só mostra o número).
  bool isPeakOver(double? restingBpm) =>
      restingBpm != null && restingBpm > 0 && maxBpm - restingBpm >= 40;
}
