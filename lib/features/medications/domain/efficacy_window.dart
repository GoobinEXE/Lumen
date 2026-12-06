import 'medication_catalog.dart';

/// Em que parte da janela a dose está agora.
enum EfficacyPhase { starting, rising, peak, between, waning, ended }

/// Faixa estimada entre a dose e o fim da janela.
class EfficacyWindow {
  const EfficacyWindow({
    required this.takenAt,
    required this.peakStart,
    required this.peakEnd,
    required this.crashTime,
    DateTime? onsetAt,
    List<(DateTime, DateTime)>? peaks,
    this.openEnded = false,
  }) : _onsetAt = onsetAt,
       _peaks = peaks;

  final DateTime takenAt;

  /// Início do primeiro pico.
  final DateTime peakStart;

  /// Fim do último pico.
  final DateTime peakEnd;
  final DateTime crashTime;
  final DateTime? _onsetAt;

  /// A fonte não dá fim por dose: [crashTime] serve só para as contas.
  final bool openEnded;
  final List<(DateTime, DateTime)>? _peaks;

  /// Quando o efeito começa; sem esse dado na fonte, junto com a tomada.
  DateTime get onsetAt => _onsetAt ?? takenAt;

  /// A fonte informa o início do efeito.
  bool get hasOnset => _onsetAt != null;

  /// Picos da dose (dois na Ritalina LA).
  List<(DateTime, DateTime)> get peaks => _peaks ?? [(peakStart, peakEnd)];

  /// Janela tirada do perfil do catálogo. Com a duração ajustada pela pessoa,
  /// início e picos escalam na mesma proporção.
  factory EfficacyWindow.fromProfile({
    required DateTime takenAt,
    required DoseEffectProfile profile,
    int? durationHours,
  }) {
    // Sem fim na fonte: 24 h só para as contas; a tela não mostra essa hora.
    final open = profile.duration == null;
    final base = open ? 24 * 60 : profile.duration!.inMinutes;
    final target = open || durationHours == null || durationHours < 1
        ? base
        : durationHours * 60;
    final scale = base <= 0 ? 1.0 : target / base;
    DateTime at(Duration d) =>
        takenAt.add(Duration(minutes: (d.inMinutes * scale).round()));
    final crash = takenAt.add(Duration(minutes: target));
    final peaks = [
      for (final peak in profile.peaks)
        (at(peak.start), at(peak.end).isAfter(crash) ? crash : at(peak.end)),
    ];
    return EfficacyWindow(
      takenAt: takenAt,
      onsetAt: profile.onset == null ? null : at(profile.onset!),
      peaks: peaks,
      peakStart: peaks.first.$1,
      peakEnd: peaks.last.$2,
      crashTime: crash,
      openEnded: open,
    );
  }

  /// Pico fica entre a tomada e o fim da janela, com início antes do fim.
  /// Janelas longas seguem o platô das 2 h até 4 h antes do término.
  factory EfficacyWindow.ofDose({
    required DateTime takenAt,
    required int durationHours,
  }) {
    final hours = durationHours < 1 ? 1 : durationHours;
    final crashTime = takenAt.add(Duration(hours: hours));
    final span = crashTime.difference(takenAt);
    var peakStart = takenAt.add(const Duration(hours: 2));
    if (!peakStart.isBefore(crashTime)) {
      peakStart = takenAt.add(Duration(microseconds: span.inMicroseconds ~/ 3));
    }

    var peakEnd = takenAt.add(Duration(hours: hours - 4));
    final endIsInside =
        peakEnd.isAfter(peakStart) &&
        (peakEnd.isBefore(crashTime) || peakEnd.isAtSameMomentAs(crashTime));
    if (!endIsInside) {
      final rest = crashTime.difference(peakStart);
      peakEnd = peakStart.add(Duration(microseconds: rest.inMicroseconds ~/ 2));
      if (!peakEnd.isAfter(peakStart)) peakEnd = crashTime;
    }

    return EfficacyWindow(
      takenAt: takenAt,
      peakStart: peakStart,
      peakEnd: peakEnd,
      crashTime: crashTime,
    );
  }

  bool isInPeak(DateTime now) =>
      now.isAfter(peakStart) && now.isBefore(peakEnd);

  /// Quanto antes do fim a barra sugere lanche leve e água.
  static const Duration reboundNoticeLead = Duration(hours: 1);

  /// Início do aviso de fim: uma hora antes de [crashTime], nunca antes da
  /// tomada. Usa só a duração cadastrada, sem previsão farmacológica.
  DateTime get reboundNoticeStart {
    final start = crashTime.subtract(reboundNoticeLead);
    return start.isBefore(takenAt) ? takenAt : start;
  }

  /// Última hora da janela cadastrada.
  bool isEnding(DateTime now) =>
      !now.isBefore(reboundNoticeStart) && now.isBefore(crashTime);

  /// Fase da janela em [now]: subindo até o pico, no pico, caindo até o fim
  /// cadastrado, e acabou depois dele.
  EfficacyPhase phaseAt(DateTime now) {
    if (!now.isBefore(crashTime)) return EfficacyPhase.ended;
    if (!now.isBefore(peakEnd)) return EfficacyPhase.waning;
    for (final peak in peaks) {
      if (!now.isBefore(peak.$1) && now.isBefore(peak.$2)) {
        return EfficacyPhase.peak;
      }
    }
    if (!now.isBefore(peakStart)) return EfficacyPhase.between;
    if (now.isBefore(onsetAt)) return EfficacyPhase.starting;
    return EfficacyPhase.rising;
  }

  /// Próximo pico a partir de [now], para o texto "segundo pico às".
  DateTime? nextPeakAfter(DateTime now) {
    for (final peak in peaks) {
      if (peak.$1.isAfter(now)) return peak.$1;
    }
    return null;
  }

  /// Posição de [instant] entre a tomada (0) e o fim (1), presa nesse
  /// intervalo. Usada para desenhar a linha do tempo da dose.
  double fractionAt(DateTime instant) {
    final total = crashTime.difference(takenAt).inMicroseconds;
    if (total <= 0) return 1;
    final done = instant.difference(takenAt).inMicroseconds / total;
    return done.clamp(0.0, 1.0);
  }
}
