/// Técnicas do Acalmar agora. O nome vai para o JSON: não renomear.
enum CalmTechnique {
  longExhale,
  cyclicSigh,
  box,
  grounding,
  muscles;

  static CalmTechnique? fromName(Object? raw) {
    for (final value in values) {
      if (value.name == raw) return value;
    }
    return null;
  }

  bool get isBreathing => breathPhases.isNotEmpty;

  /// Um ciclo de respiração; vazio nas técnicas sem respiração guiada.
  ///
  /// 4 s para inspirar e 6 s para soltar: Magnon 2021. Quadrada com 4 em cada
  /// fase: folheto do NHS (Sherwood Forest). Balban 2023 descreve o suspiro
  /// cíclico sem fixar segundos; 3 + 2 + 6 é a contagem do Lumen, com a
  /// expiração maior que a soma das inspirações.
  List<CalmPhase> get breathPhases => switch (this) {
    longExhale => const [
      CalmPhase(CalmPhaseKind.inhale, 4, from: 0, to: 1),
      CalmPhase(CalmPhaseKind.exhale, 6, from: 1, to: 0),
    ],
    cyclicSigh => const [
      CalmPhase(CalmPhaseKind.inhale, 3, from: 0, to: 0.75),
      CalmPhase(CalmPhaseKind.topUp, 2, from: 0.75, to: 1),
      CalmPhase(CalmPhaseKind.exhale, 6, from: 1, to: 0),
    ],
    box => const [
      CalmPhase(CalmPhaseKind.inhale, 4, from: 0, to: 1),
      CalmPhase(CalmPhaseKind.hold, 4, from: 1, to: 1),
      CalmPhase(CalmPhaseKind.exhale, 4, from: 1, to: 0),
      CalmPhase(CalmPhaseKind.rest, 4, from: 0, to: 0),
    ],
    grounding || muscles => const [],
  };

  /// Oferecida quando esta não ajudou: troca respiração por aterramento, e o
  /// contrário.
  CalmTechnique get alternative => isBreathing ? grounding : longExhale;
}

enum CalmPhaseKind { inhale, topUp, hold, exhale, rest, tense, release }

/// Um trecho contado em segundos. [from] e [to] dizem quanto o círculo está
/// cheio no começo e no fim, de 0 a 1.
class CalmPhase {
  const CalmPhase(
    this.kind,
    this.seconds, {
    required this.from,
    required this.to,
  });

  final CalmPhaseKind kind;
  final int seconds;
  final double from;
  final double to;
}

/// Apertar e soltar um grupo de músculos: 5 s de tensão (Oxford Health NHS) e
/// 10 s de descanso.
const musclePhases = [
  CalmPhase(CalmPhaseKind.tense, 5, from: 0, to: 1),
  CalmPhase(CalmPhaseKind.release, 10, from: 1, to: 0),
];

/// Uma volta de apertar e soltar.
const muscleRound = Duration(seconds: 15);

/// Grupos do relaxamento curto, de cima para baixo.
enum CalmMuscleGroup { hands, shoulders, face, legs, feet }

/// Durações oferecidas para a respiração, em minutos.
const calmMinuteOptions = [1, 3, 5];

int _cycleSeconds(List<CalmPhase> phases) =>
    phases.fold(0, (sum, phase) => sum + phase.seconds);

/// [minutes] arredondado para cima até fechar um ciclo: a sessão nunca acaba
/// no meio de uma respiração.
Duration calmSessionLength(List<CalmPhase> phases, int minutes) {
  final cycle = _cycleSeconds(phases);
  return Duration(seconds: (minutes * 60 / cycle).ceil() * cycle);
}

/// Onde a contagem está em um instante.
class CalmMoment {
  const CalmMoment({
    required this.phase,
    required this.phaseIndex,
    required this.phaseSecondsLeft,
    required this.secondsLeft,
    required this.level,
    required this.done,
  });

  final CalmPhase phase;

  /// Conta desde o início da sessão: muda a cada troca de fase.
  final int phaseIndex;
  final int phaseSecondsLeft;
  final int secondsLeft;

  /// Quanto o círculo está cheio, de 0 a 1.
  final double level;
  final bool done;
}

/// Lê a contagem pelo tempo que passou desde o início, sem acumular tiques:
/// voltar do segundo plano cai no ponto certo.
CalmMoment calmMomentAt(
  List<CalmPhase> phases,
  Duration elapsed,
  Duration total,
) {
  final totalMs = total.inMilliseconds;
  final ms = elapsed.inMilliseconds.clamp(0, totalMs);
  if (ms >= totalMs) {
    return CalmMoment(
      phase: phases.last,
      phaseIndex: totalMs ~/ (_cycleSeconds(phases) * 1000) * phases.length - 1,
      phaseSecondsLeft: 0,
      secondsLeft: 0,
      level: phases.last.to,
      done: true,
    );
  }
  final cycleMs = _cycleSeconds(phases) * 1000;
  var inCycle = ms % cycleMs;
  var index = 0;
  while (inCycle >= phases[index].seconds * 1000) {
    inCycle -= phases[index].seconds * 1000;
    index++;
  }
  final phase = phases[index];
  final t = inCycle / (phase.seconds * 1000);
  // Suaviza as pontas: o círculo não dá tranco na troca de fase.
  final eased = t * t * (3 - 2 * t);
  return CalmMoment(
    phase: phase,
    phaseIndex: ms ~/ cycleMs * phases.length + index,
    phaseSecondsLeft: ((phase.seconds * 1000 - inCycle) / 1000).ceil(),
    secondsLeft: ((totalMs - ms) / 1000).ceil(),
    level: phase.from + (phase.to - phase.from) * eased,
    done: false,
  );
}
