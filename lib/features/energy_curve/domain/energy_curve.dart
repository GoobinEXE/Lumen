import '../../routine_mood/domain/mood_entry.dart';

/// Ponto da curva: hora do dia (0–24, fracionada) e nível de 1 a 5.
class EnergyPoint {
  const EnergyPoint(this.hour, this.level);

  final double hour;
  final double level;
}

/// Faixa de horas no eixo do dia (sono, janela do remédio).
class HourBand {
  const HourBand(this.startHour, this.endHour);

  final double startHour;
  final double endHour;
}

/// Curva de energia e foco do dia (VIS01). Só usa o que foi registrado ou
/// lido: os check-ins dão os pontos, o sono e a janela do remédio são faixas.
/// Nada é estimado entre dois check-ins além da linha que os liga.
class DayEnergyCurve {
  const DayEnergyCurve({
    required this.energy,
    required this.focus,
    required this.sleepBands,
    required this.medicationBands,
  });

  final List<EnergyPoint> energy;
  final List<EnergyPoint> focus;
  final List<HourBand> sleepBands;
  final List<HourBand> medicationBands;

  bool get hasCheckIns => energy.isNotEmpty;
}

/// Hora fracionada de [at] dentro de [day] (antes do dia = 0, depois = 24).
double hourOfDay(DateTime at, DateTime day) {
  final start = DateTime(day.year, day.month, day.day);
  final hours = at.difference(start).inMinutes / 60.0;
  return hours.clamp(0.0, 24.0);
}

double energyLevel(EnergyLevel level) => switch (level) {
  EnergyLevel.drained => 1,
  EnergyLevel.low => 2,
  EnergyLevel.balanced => 3,
  EnergyLevel.energized => 4,
  EnergyLevel.hyper => 5,
};

/// Foco em 1–5: paralisado embaixo, hiperfoco no alto.
double focusLevel(FocusState focus) => switch (focus) {
  FocusState.paralyzed => 1,
  FocusState.scattered => 2,
  FocusState.focused => 4,
  FocusState.hyperfocus => 5,
};

/// [doseWindows] são pares (tomada, fim da duração cadastrada).
DayEnergyCurve buildDayEnergyCurve({
  required DateTime day,
  required List<MoodEntry> checkIns,
  List<(DateTime, DateTime)> sleep = const [],
  List<(DateTime, DateTime)> doseWindows = const [],
}) {
  final dayStart = DateTime(day.year, day.month, day.day);
  final dayEnd = dayStart.add(const Duration(days: 1));
  final sorted = [...checkIns]
    ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
  final inDay = [
    for (final e in sorted)
      if (!e.timestamp.isBefore(dayStart) && e.timestamp.isBefore(dayEnd)) e,
  ];

  List<HourBand> bands(List<(DateTime, DateTime)> spans) => [
    for (final (start, end) in spans)
      if (end.isAfter(dayStart) && start.isBefore(dayEnd))
        HourBand(hourOfDay(start, day), hourOfDay(end, day)),
  ];

  return DayEnergyCurve(
    energy: [
      for (final e in inDay)
        EnergyPoint(hourOfDay(e.timestamp, day), energyLevel(e.energy)),
    ],
    focus: [
      for (final e in inDay)
        EnergyPoint(hourOfDay(e.timestamp, day), focusLevel(e.focus)),
    ],
    sleepBands: bands(sleep),
    medicationBands: bands(doseWindows),
  );
}
