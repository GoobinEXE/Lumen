import '../../routine_mood/domain/mood_entry.dart';

/// Fase estimada do ciclo, a partir dos inícios de menstruação marcados pela
/// pessoa. É uma conta de calendário, não um diagnóstico.
enum CyclePhase { menstrual, follicular, ovulatory, luteal, lateLuteal }

/// Leitura do ciclo num dia: dia do ciclo (1 = início marcado), duração média
/// usada e a fase estimada.
class CycleReading {
  const CycleReading({
    required this.cycleDay,
    required this.averageLength,
    required this.phase,
  });

  final int cycleDay;
  final int averageLength;
  final CyclePhase phase;

  /// Leitura em formato estável, para export e para o contexto de um
  /// assistente no futuro. Continua sendo estimativa de calendário.
  Map<String, dynamic> toMap() => {
    'cycleDay': cycleDay,
    'averageLength': averageLength,
    'phase': phase.name,
    'source': 'lumen_calendar_estimate',
  };
}

/// O que o bloco do ciclo mostra no Dia.
enum CycleDayMode {
  /// Nada: ciclo desligado e sem pergunta pendente.
  hidden,

  /// Pergunta uma vez se a pessoa quer acompanhar (perfil feminino).
  prompt,

  /// Dia e fase do ciclo, com o atalho de marcar o início.
  tracking,
}

/// Perfil feminino sem resposta vê a pergunta uma vez; quem ligou vê o
/// acompanhamento, qualquer que seja o sexo informado.
CycleDayMode cycleDayMode({
  required String? biologicalSex,
  required bool enabled,
  required bool promptAnswered,
}) {
  if (enabled) return CycleDayMode.tracking;
  if (biologicalSex == 'female' && !promptAnswered) {
    return CycleDayMode.prompt;
  }
  return CycleDayMode.hidden;
}

/// O Perfil oferece o ciclo a quem não marcou sexo masculino, e a quem já
/// liga o acompanhamento.
bool cycleSectionOffered({
  required String? biologicalSex,
  required bool enabled,
}) => enabled || biologicalSex != 'male';

/// Inícios marcados, ordenados e sem repetir o mesmo dia.
List<DateTime> normalizeCycleStarts(Iterable<DateTime> starts) {
  final days = {for (final d in starts) DateTime(d.year, d.month, d.day)};
  return days.toList()..sort();
}

/// Duração média dos ciclos completos marcados. Ciclos fora de 15–60 dias
/// (marcação esquecida) não entram. Sem ciclo completo, 28.
int averageCycleLength(List<DateTime> starts) {
  final sorted = normalizeCycleStarts(starts);
  final lengths = <int>[];
  for (var i = 1; i < sorted.length; i++) {
    final len = sorted[i].difference(sorted[i - 1]).inDays;
    if (len >= 15 && len <= 60) lengths.add(len);
  }
  if (lengths.isEmpty) return 28;
  final recent = lengths.length > 6
      ? lengths.sublist(lengths.length - 6)
      : lengths;
  return (recent.reduce((a, b) => a + b) / recent.length).round();
}

/// Fase do ciclo em [day]. Nulo sem início marcado antes do dia, ou quando o
/// último início está mais de 60 dias atrás (a conta deixa de valer).
CycleReading? cycleReadingOn(List<DateTime> starts, DateTime day) {
  final sorted = normalizeCycleStarts(starts);
  final target = DateTime(day.year, day.month, day.day);
  DateTime? last;
  for (final s in sorted) {
    if (s.isAfter(target)) break;
    last = s;
  }
  if (last == null) return null;
  final cycleDay = target.difference(last).inDays + 1;
  if (cycleDay > 60) return null;
  final avg = averageCycleLength(sorted);
  final ovulation = avg - 14;
  final CyclePhase phase;
  if (cycleDay <= 5) {
    phase = CyclePhase.menstrual;
  } else if (cycleDay < ovulation - 1) {
    phase = CyclePhase.follicular;
  } else if (cycleDay <= ovulation + 1) {
    phase = CyclePhase.ovulatory;
  } else if (cycleDay <= avg - 5) {
    phase = CyclePhase.luteal;
  } else {
    phase = CyclePhase.lateLuteal;
  }
  return CycleReading(cycleDay: cycleDay, averageLength: avg, phase: phase);
}

/// Check-ins com foco disperso ou paralisado, separados entre a lútea tardia
/// e o resto do ciclo. Serve para a pessoa e o profissional olharem juntos.
class CycleFocusSplit {
  const CycleFocusSplit({
    required this.lateLutealCheckIns,
    required this.lateLutealLowFocus,
    required this.otherCheckIns,
    required this.otherLowFocus,
  });

  final int lateLutealCheckIns;
  final int lateLutealLowFocus;
  final int otherCheckIns;
  final int otherLowFocus;

  /// Só diz algo com pelo menos 3 check-ins de cada lado.
  bool get hasEnoughData => lateLutealCheckIns >= 3 && otherCheckIns >= 3;
}

CycleFocusSplit cycleFocusSplit(List<DateTime> starts, List<MoodEntry> mood) {
  var lateCount = 0, lateLow = 0, otherCount = 0, otherLow = 0;
  for (final entry in mood) {
    final reading = cycleReadingOn(starts, entry.timestamp);
    if (reading == null) continue;
    final low =
        entry.focus == FocusState.scattered ||
        entry.focus == FocusState.paralyzed;
    if (reading.phase == CyclePhase.lateLuteal) {
      lateCount++;
      if (low) lateLow++;
    } else {
      otherCount++;
      if (low) otherLow++;
    }
  }
  return CycleFocusSplit(
    lateLutealCheckIns: lateCount,
    lateLutealLowFocus: lateLow,
    otherCheckIns: otherCount,
    otherLowFocus: otherLow,
  );
}
