import 'calm_technique.dart';

/// Escolhas da pessoa para o Acalmar agora.
class CalmSettings {
  const CalmSettings({
    this.first = CalmTechnique.longExhale,
    this.minutes = 3,
    this.haptics = true,
    this.record = true,
  });

  /// Técnica que abre pronta para começar.
  final CalmTechnique first;

  /// Duração da respiração.
  final int minutes;
  final bool haptics;

  /// Guardar as sessões na linha do dia.
  final bool record;

  CalmSettings copyWith({
    CalmTechnique? first,
    int? minutes,
    bool? haptics,
    bool? record,
  }) => CalmSettings(
    first: first ?? this.first,
    minutes: minutes ?? this.minutes,
    haptics: haptics ?? this.haptics,
    record: record ?? this.record,
  );

  Map<String, dynamic> toMap() => {
    'first': first.name,
    'minutes': minutes,
    'haptics': haptics,
    'record': record,
  };

  factory CalmSettings.fromMap(Object? raw) {
    if (raw is! Map) return const CalmSettings();
    final minutes = raw['minutes'];
    return CalmSettings(
      first: CalmTechnique.fromName(raw['first']) ?? CalmTechnique.longExhale,
      minutes: calmMinuteOptions.contains(minutes) ? minutes as int : 3,
      haptics: raw['haptics'] != false,
      record: raw['record'] != false,
    );
  }
}
