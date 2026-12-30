import '../../core/time/lumen_day.dart';

/// De onde veio o sinal de sono.
enum SleepSignalSource {
  /// Tempo "Na cama" que o próprio iPhone grava no app Saúde (horário de
  /// sono do Saúde), lido com a permissão de sono que o Lumen já tem.
  iphoneInBed,

  /// Filtro de Foco do Lumen no Foco Sono do iPhone.
  sleepFocus,

  /// Atalho "Fui dormir" do Lumen (Relaxar, app Atalhos ou Siri).
  shortcut,

  /// Detecção de sono do Google Play Services (Sleep API) no Android.
  androidSleepDetection,
}

/// O que o sinal diz: começou a dormir, acordou, ou um trecho inteiro de
/// sono (início e fim).
enum SleepSignalKind { asleep, awake, segment }

/// Um sinal de sono do sistema. Não é dado de saúde do Lumen: serve só para
/// saber quando o dia da pessoa terminou e o seguinte começou.
class SleepSignal {
  const SleepSignal({
    required this.source,
    required this.kind,
    required this.start,
    this.end,
  });

  final SleepSignalSource source;
  final SleepSignalKind kind;
  final DateTime start;

  /// Fim do trecho ([SleepSignalKind.segment]).
  final DateTime? end;

  /// Mesmo sinal lido duas vezes (caixa de entrada e releitura do Saúde).
  String get dedupeKey =>
      '${source.name}|${kind.name}|${start.millisecondsSinceEpoch}|'
      '${end?.millisecondsSinceEpoch ?? ''}';

  Map<String, dynamic> toMap() => {
    'source': source.name,
    'kind': kind.name,
    'start': start.millisecondsSinceEpoch,
    if (end != null) 'end': end!.millisecondsSinceEpoch,
  };

  /// Lê o formato do Dart e o das pontes nativas (milissegundos desde 1970
  /// ou ISO 8601). Sinal ilegível volta `null`.
  static SleepSignal? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final source = SleepSignalSource.values
        .where((s) => s.name == raw['source'])
        .firstOrNull;
    final kind = SleepSignalKind.values
        .where((k) => k.name == raw['kind'])
        .firstOrNull;
    final start = _time(raw['start']);
    if (source == null || kind == null || start == null) return null;
    final end = _time(raw['end']);
    if (kind == SleepSignalKind.segment &&
        (end == null || !end.isAfter(start))) {
      return null;
    }
    return SleepSignal(
      source: source,
      kind: kind,
      start: start,
      end: kind == SleepSignalKind.segment ? end : null,
    );
  }

  static DateTime? _time(Object? value) {
    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch(value.toInt());
    }
    if (value is String) return DateTime.tryParse(value)?.toLocal();
    return null;
  }
}

/// Intervalo máximo entre "começou a dormir" e "acordou" para os dois
/// formarem uma noite.
const maxSleepPairGap = Duration(hours: 16);

/// Noites que os sinais descrevem: cada trecho e cada par "dormiu" seguido de
/// "acordou". Noite com menos de 3 h fica de fora no dia do Lumen
/// ([LumenDayClock.minMainSleep]).
List<SleepBoundary> sleepBoundariesFromSignals(List<SleepSignal> signals) {
  final result = <SleepBoundary>[];
  for (final signal in signals) {
    if (signal.kind == SleepSignalKind.segment) {
      result.add(SleepBoundary(onset: signal.start, wake: signal.end!));
    }
  }
  final events =
      signals.where((s) => s.kind != SleepSignalKind.segment).toList()
        ..sort((a, b) => a.start.compareTo(b.start));
  DateTime? asleepAt;
  for (final event in events) {
    if (event.kind == SleepSignalKind.asleep) {
      // O último "dormiu" antes do "acordou" vale (Foco ligado de novo).
      asleepAt = event.start;
      continue;
    }
    final onset = asleepAt;
    if (onset == null) continue;
    final gap = event.start.difference(onset);
    if (gap > Duration.zero && gap <= maxSleepPairGap) {
      result.add(SleepBoundary(onset: onset, wake: event.start));
    }
    asleepAt = null;
  }
  return result;
}

/// Noite mais recente com 3 h ou mais, ou `null`.
SleepBoundary? latestSignalSleep(List<SleepSignal> signals) {
  SleepBoundary? best;
  for (final boundary in sleepBoundariesFromSignals(signals)) {
    if (boundary.duration < LumenDayClock.minMainSleep) continue;
    if (best == null || boundary.wake.isAfter(best.wake)) best = boundary;
  }
  return best;
}
