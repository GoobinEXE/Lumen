import '../../routine_mood/domain/mood_entry.dart';

/// O que o gráfico desenha.
enum EnergySeries { energy, focus, sleep, medication }

/// Parte do dia pelo relógio. A madrugada antes de dormir continua no dia do
/// Lumen anterior; aqui vale só a hora.
enum DayPart {
  morning(5, 12),
  afternoon(12, 18),
  evening(18, 24),
  lateNight(0, 5);

  const DayPart(this.startHour, this.endHour);

  final int startHour;
  final int endHour;

  static DayPart of(DateTime at) => values.firstWhere(
    (part) => at.hour >= part.startHour && at.hour < part.endHour,
  );
}

/// Filtros de Energia e foco. Valem para o gráfico e para todos os módulos.
class EnergyFilter {
  const EnergyFilter({
    this.hiddenSeries = const {},
    this.dayParts = const {},
    this.sensoryOverload,
    this.tookMedication,
  });

  final Set<EnergySeries> hiddenSeries;

  /// Vazio = o dia inteiro.
  final Set<DayPart> dayParts;

  /// `null` = tanto faz.
  final bool? sensoryOverload;
  final bool? tookMedication;

  bool shows(EnergySeries series) => !hiddenSeries.contains(series);

  /// Grupos de filtro mexidos, para o número no botão.
  int get activeCount =>
      (hiddenSeries.isEmpty ? 0 : 1) +
      (dayParts.isEmpty ? 0 : 1) +
      (sensoryOverload == null ? 0 : 1) +
      (tookMedication == null ? 0 : 1);

  bool matches(MoodEntry entry) =>
      (dayParts.isEmpty || dayParts.contains(DayPart.of(entry.timestamp))) &&
      (sensoryOverload == null || entry.sensoryOverload == sensoryOverload) &&
      (tookMedication == null || entry.tookMedication == tookMedication);

  EnergyFilter toggleSeries(EnergySeries series) =>
      _with(hiddenSeries: _toggled(hiddenSeries, series));

  /// Marcar as quatro partes é o dia inteiro, o mesmo que nenhuma.
  EnergyFilter toggleDayPart(DayPart part) {
    final next = _toggled(dayParts, part);
    return _with(
      dayParts: next.length == DayPart.values.length ? const {} : next,
    );
  }

  EnergyFilter withSensoryOverload(bool? value) => EnergyFilter(
    hiddenSeries: hiddenSeries,
    dayParts: dayParts,
    sensoryOverload: value,
    tookMedication: tookMedication,
  );

  EnergyFilter withTookMedication(bool? value) => EnergyFilter(
    hiddenSeries: hiddenSeries,
    dayParts: dayParts,
    sensoryOverload: sensoryOverload,
    tookMedication: value,
  );

  EnergyFilter _with({
    Set<EnergySeries>? hiddenSeries,
    Set<DayPart>? dayParts,
  }) => EnergyFilter(
    hiddenSeries: hiddenSeries ?? this.hiddenSeries,
    dayParts: dayParts ?? this.dayParts,
    sensoryOverload: sensoryOverload,
    tookMedication: tookMedication,
  );

  static Set<T> _toggled<T>(Set<T> set, T value) =>
      set.contains(value) ? ({...set}..remove(value)) : {...set, value};
}
