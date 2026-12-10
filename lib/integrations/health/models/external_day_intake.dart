/// Identificador do Lumen como fonte no app de saúde (bundle id no iOS,
/// pacote no Android). O que vem dele já está no contador do Dia.
const lumenHealthSourceId = 'dev.prism.lumen';

/// Tipo de amostra lida para a volta da ponte de água e atenção plena.
enum IntakeSampleKind { water, mindfulness }

/// Amostra crua do app de saúde, já com a fonte.
class IntakeSample {
  const IntakeSample({
    required this.kind,
    required this.sourceId,
    this.liters = 0,
    this.minutes = 0,
  });

  final IntakeSampleKind kind;
  final String sourceId;
  final double liters;
  final double minutes;
}

/// Água e atenção plena registradas por outros apps num dia (ponte mútua,
/// DD §9.0). Sem permissão ou sem registro: zero, nunca valor estimado.
class ExternalDayIntake {
  const ExternalDayIntake({this.waterLiters = 0, this.mindfulMinutes = 0});

  static const empty = ExternalDayIntake();

  final double waterLiters;
  final int mindfulMinutes;

  bool get isEmpty => waterLiters <= 0 && mindfulMinutes <= 0;

  Map<String, dynamic> toMap() => {
    'waterLiters': waterLiters,
    'mindfulMinutes': mindfulMinutes,
  };

  factory ExternalDayIntake.fromMap(Map<String, dynamic> map) {
    final water = map['waterLiters'];
    final minutes = map['mindfulMinutes'];
    return ExternalDayIntake(
      waterLiters: water is num ? water.toDouble() : 0,
      mindfulMinutes: minutes is num ? minutes.round() : 0,
    );
  }

  /// Soma as amostras de outros apps. A fonte do Lumen fica de fora, para
  /// o copo do Dia não aparecer duas vezes.
  factory ExternalDayIntake.fromSamples(
    Iterable<IntakeSample> samples, {
    String ownSourceId = lumenHealthSourceId,
  }) {
    var liters = 0.0;
    var minutes = 0.0;
    for (final sample in samples) {
      if (sample.sourceId == ownSourceId) continue;
      switch (sample.kind) {
        case IntakeSampleKind.water:
          if (sample.liters > 0) liters += sample.liters;
        case IntakeSampleKind.mindfulness:
          if (sample.minutes > 0) minutes += sample.minutes;
      }
    }
    return ExternalDayIntake(
      waterLiters: liters,
      mindfulMinutes: minutes.round(),
    );
  }
}
