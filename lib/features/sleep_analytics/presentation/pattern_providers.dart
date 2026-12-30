import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../../integrations/health/models/daily_recovery_snapshot.dart';
import '../../../integrations/health/models/sleep_record.dart';
import '../../profile/data/user_profile_repository.dart';
import '../data/pattern_period_prefs.dart';
import '../domain/pattern_engine.dart';
import '../domain/pattern_finding.dart';

/// Período escolhido em Seus padrões; o card do Início usa o mesmo.
final patternPeriodProvider = StateNotifierProvider<PatternPeriodNotifier, int>(
  (ref) => PatternPeriodNotifier(ref),
);

class PatternPeriodNotifier extends StateNotifier<int> {
  PatternPeriodNotifier(this._ref)
    : super(readPatternPeriod(_ref.read(sharedPreferencesProvider)));

  final Ref _ref;

  Future<void> select(int days) async {
    if (!patternPeriodChoices.contains(days) || days == state) return;
    state = days;
    await writePatternPeriod(_ref.read(sharedPreferencesProvider), days);
  }
}

typedef PatternHealthData = ({
  List<SleepRecord> sleep,
  List<DailyRecoverySnapshot> recovery,
});

/// O que muda no histórico curto quando há leitura nova: quantas noites, o
/// último despertar, quantos dias de recuperação e a última HRV. A volta ao
/// app relê o histórico e quase sempre traz o mesmo.
final _recentReadingsProvider =
    Provider<AsyncValue<(int, DateTime?, int, double?)>>((ref) {
      final sleep = ref.watch(sleepHistoryProvider);
      final recovery = ref.watch(recoveryHistoryProvider);
      final nights = sleep.valueOrNull;
      final days = recovery.valueOrNull;
      if (nights != null && days != null) {
        return AsyncData((
          nights.length,
          nights.firstOrNull?.wakeTime,
          days.length,
          days.firstOrNull?.hrvMs,
        ));
      }
      for (final failed in [sleep, recovery]) {
        if (failed.hasError) {
          return AsyncError(failed.error!, failed.stackTrace!);
        }
      }
      return const AsyncLoading();
    });

/// Sono e recuperação de um período. Até 14 dias reaproveita a leitura do
/// Início; acima disso lê de novo, sem as amostras de FC, que pesam e não
/// entram em nenhuma comparação, e só quando [_recentReadingsProvider] muda.
final patternHealthProvider = FutureProvider.family<PatternHealthData, int>((
  ref,
  days,
) async {
  if (days <= kHealthHistoryDays) {
    return (
      sleep: await ref.watch(sleepHistoryProvider.future),
      recovery: await ref.watch(recoveryHistoryProvider.future),
    );
  }
  final recent = ref.watch(_recentReadingsProvider);
  if (recent.hasError) {
    Error.throwWithStackTrace(recent.error!, recent.stackTrace!);
  }
  // Sem o histórico curto ainda: espera, e a chegada dele refaz a leitura.
  if (!recent.hasValue) return Completer<PatternHealthData>().future;
  final health = ref.watch(healthServiceProvider);
  return (
    sleep: await health.getSleepHistory(days: days, withHeartRate: false),
    recovery: await health.getRecoveryHistory(days: days),
  );
});

/// Comparações de um período (14, 30 ou 90 dias).
final patternReportProvider = Provider.family<AsyncValue<PatternReport>, int>((
  ref,
  days,
) {
  final entries = ref.watch(moodEntriesProvider);
  final health = ref.watch(patternHealthProvider(days));
  final rhythm = ref.watch(userProfileProvider).rhythm;
  final today = ref.watch(lumenTodayProvider);
  if (entries.hasError && !entries.hasValue) {
    return AsyncValue.error(entries.error!, entries.stackTrace!);
  }
  return health.whenData(
    (data) => PatternEngine.analyze(
      moodEntries: entries.valueOrNull ?? const [],
      sleepRecords: data.sleep,
      recoverySnapshots: data.recovery,
      today: today,
      periodDays: days,
      sleepTime: rhythm.sleepTime,
      workDays: rhythm.workDays,
    ),
  );
});

/// Menor período usado no export: 7 dias não bastam para comparar.
const exportPatternMinDays = 30;

/// Comparações para PDF, WhatsApp e card do período escolhido na Pasta.
final exportPatternReportProvider =
    Provider.family<AsyncValue<PatternReport>, int>(
      (ref, periodDays) => ref.watch(
        patternReportProvider(
          periodDays < exportPatternMinDays ? exportPatternMinDays : periodDays,
        ),
      ),
    );
