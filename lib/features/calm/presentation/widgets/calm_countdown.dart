import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/calm_technique.dart';
import '../calm_providers.dart';

/// Conta as [phases] pelo relógio, do momento em que aparece até [total].
/// O [builder] roda na troca de segundo; o círculo ouve o nível a cada quadro.
class CalmCountdown extends ConsumerStatefulWidget {
  const CalmCountdown({
    super.key,
    required this.phases,
    required this.total,
    required this.haptics,
    required this.onDone,
    required this.builder,
  });

  final List<CalmPhase> phases;
  final Duration total;
  final bool haptics;
  final VoidCallback onDone;
  final Widget Function(
    BuildContext context,
    CalmMoment moment,
    ValueListenable<double> level,
  )
  builder;

  @override
  ConsumerState<CalmCountdown> createState() => _CalmCountdownState();
}

class _CalmCountdownState extends ConsumerState<CalmCountdown>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) => _sync());
  Timer? _timer;
  late final DateTime _startedAt;
  late CalmMoment _moment;
  late final ValueNotifier<double> _level;
  bool _finished = false;

  DateTime _now() => ref.read(calmClockProvider)();

  @override
  void initState() {
    super.initState();
    _startedAt = _now();
    _moment = calmMomentAt(widget.phases, Duration.zero, widget.total);
    _level = ValueNotifier(_moment.level);
    if (widget.haptics) HapticFeedback.lightImpact();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_finished) return;
    // Sem movimento não há quadro para desenhar: quatro leituras por segundo
    // bastam para o número trocar na hora.
    if (MediaQuery.disableAnimationsOf(context)) {
      _ticker.stop();
      _timer ??= Timer.periodic(
        const Duration(milliseconds: 250),
        (_) => _sync(),
      );
    } else {
      _timer?.cancel();
      _timer = null;
      if (!_ticker.isActive) _ticker.start();
    }
  }

  void _sync() {
    if (_finished) return;
    final next = calmMomentAt(
      widget.phases,
      _now().difference(_startedAt),
      widget.total,
    );
    _level.value = next.level;
    if (next.done) {
      _finished = true;
      _ticker.stop();
      _timer?.cancel();
      if (widget.haptics) HapticFeedback.lightImpact();
      widget.onDone();
      return;
    }
    final phaseChanged = next.phaseIndex != _moment.phaseIndex;
    if (!phaseChanged &&
        next.phaseSecondsLeft == _moment.phaseSecondsLeft &&
        next.secondsLeft == _moment.secondsLeft) {
      return;
    }
    if (phaseChanged && widget.haptics) HapticFeedback.lightImpact();
    setState(() => _moment = next);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ticker.dispose();
    _level.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _moment, _level);
}
