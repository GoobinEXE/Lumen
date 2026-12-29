import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/pattern_finding.dart';
import 'pattern_providers.dart';

/// [patternReportProvider] com o último relatório na tela enquanto o sono é
/// relido. Quando o Início ou a volta ao app invalida o histórico de sono, o
/// provider original vai a `loading` sem valor, e o card e a tela piscariam.
final lastPatternReportProvider =
    NotifierProvider.family<LastPatternReport, AsyncValue<PatternReport>, int>(
      LastPatternReport.new,
    );

class LastPatternReport extends FamilyNotifier<AsyncValue<PatternReport>, int> {
  PatternReport? _last;

  @override
  AsyncValue<PatternReport> build(int arg) {
    final next = ref.watch(patternReportProvider(arg));
    final value = next.valueOrNull;
    if (value != null) {
      _last = value;
      return next;
    }
    final kept = _last;
    return next is AsyncLoading && kept != null ? AsyncData(kept) : next;
  }
}
