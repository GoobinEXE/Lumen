import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../features/health_sync/data/health_source_prefs.dart';
import '../features/health_sync/data/health_sync_prefs.dart';
import '../features/health_sync/service/routine_health_mirror.dart';
import '../features/routine_mood/data/mood_repository.dart';
import '../features/routine_mood/domain/mood_entry.dart';
import '../features/sleep_analytics/domain/correlation_engine.dart';
import '../integrations/sleep_signals/sleep_signal.dart';
import '../integrations/sleep_signals/sleep_signal_store.dart';
import '../integrations/health/facade_health_service.dart';
import '../integrations/health/health_app_source.dart';
import '../integrations/health/health_service.dart';
import '../integrations/health/health_source_preference.dart';
import '../integrations/health/models/daily_environment_snapshot.dart';
import '../integrations/health/models/daily_recovery_snapshot.dart';
import '../integrations/health/models/external_day_intake.dart';
import '../integrations/health/models/sleep_record.dart';
import '../integrations/system/system_alarm.dart';
import '../features/state_of_mind/domain/state_of_mind_entry.dart';
import 'localization/correlation_copy.dart';
import 'localization/locale_provider.dart';
import 'time/civil_day.dart';
import 'time/lumen_day_store.dart';

/// Provedor de SharedPreferences (inicializado no main)
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'SharedPreferences precisa ser inicializado no main',
  );
});

/// Alarme do sistema (AlarmKit, iOS 26+). No-op fora do iPhone.
final systemAlarmProvider = Provider<SystemAlarm>((ref) => SystemAlarm());

/// Permissão de alarmes do sistema; o seletor de nível mostra quando falta.
final systemAlarmStatusProvider = FutureProvider.autoDispose<SystemAlarmStatus>(
  (ref) {
    return ref.watch(systemAlarmProvider).status();
  },
);

/// Fonte de saúde escolhida em Ajustes (só conta no Android).
final healthSourcePreferenceProvider =
    StateNotifierProvider<
      HealthSourcePreferenceNotifier,
      HealthSourcePreference
    >((ref) {
      return HealthSourcePreferenceNotifier(
        ref.watch(sharedPreferencesProvider),
      );
    });

/// Serviço de Saúde (HealthKit / Samsung Health / Health Connect). Trocar a
/// fonte em Ajustes recria o serviço e recarrega sono e recuperação.
final healthServiceProvider = Provider<HealthService>((ref) {
  return FacadeHealthService(
    preference: ref.watch(healthSourcePreferenceProvider),
  );
});

/// Estado da fonte de saúde para Ajustes e para a gaveta de consentimento.
class HealthSourceStatus {
  const HealthSourceStatus({
    required this.active,
    required this.offersChoice,
    required this.samsungInstalled,
    this.samsungStatus,
  });

  final HealthAppSource active;
  final bool offersChoice;
  final bool samsungInstalled;
  final String? samsungStatus;
}

final healthSourceStatusProvider = FutureProvider<HealthSourceStatus>((
  ref,
) async {
  final health = ref.watch(healthServiceProvider);
  await health.initialize();
  return HealthSourceStatus(
    active: health.activeSource,
    offersChoice: health.offersSourceChoice,
    samsungInstalled: health.samsungHealthInstalled,
    samsungStatus: health.samsungStatus,
  );
});

/// Histórico de Sono dos últimos 14 dias. A noite mais recente fica guardada
/// no aparelho: ela diz quando o dia do Lumen virou.
final sleepHistoryProvider = FutureProvider<List<SleepRecord>>((ref) async {
  final healthService = ref.watch(healthServiceProvider);
  await healthService.initialize();
  final records = await healthService.getSleepHistory(days: kHealthHistoryDays);
  final prefs = ref.read(sharedPreferencesProvider);
  var changed = await rememberLastSleep(prefs, records);
  // Sem relógio, o "Na cama" do iPhone ainda diz quando o dia virou.
  final inBed = await healthService.getInBedIntervals();
  await recordSleepSignals(prefs, [
    for (final interval in inBed)
      SleepSignal(
        source: SleepSignalSource.iphoneInBed,
        kind: SleepSignalKind.segment,
        start: interval.start,
        end: interval.end,
      ),
  ]);
  if (await rememberSleepFromSignals(prefs)) changed = true;
  if (changed) ref.invalidate(lumenDayClockProvider);
  return records;
});

/// Dias lidos do app de saúde para os cards e insights da Início.
const int kHealthHistoryDays = 14;

/// Sono do período do export (7, 14 ou 30 dias). Até [kHealthHistoryDays]
/// reaproveita o histórico da Início; acima disso lê de novo. Recarrega junto
/// com o histórico (pull-to-refresh, consent do Health).
final exportSleepHistoryProvider =
    FutureProvider.family<List<SleepRecord>, int>((ref, days) async {
      final base = await ref.watch(sleepHistoryProvider.future);
      if (days <= kHealthHistoryDays) return base;
      return ref.watch(healthServiceProvider).getSleepHistory(days: days);
    });

/// Histórico de recuperação (HRV, FC repouso, passos, exercício)
final recoveryHistoryProvider = FutureProvider<List<DailyRecoverySnapshot>>((
  ref,
) async {
  final healthService = ref.watch(healthServiceProvider);
  await healthService.initialize();
  return healthService.getRecoveryHistory(days: kHealthHistoryDays);
});

/// Recuperação do período do export, com a mesma regra do sono.
final exportRecoveryHistoryProvider =
    FutureProvider.family<List<DailyRecoverySnapshot>, int>((ref, days) async {
      final base = await ref.watch(recoveryHistoryProvider.future);
      if (days <= kHealthHistoryDays) return base;
      return ref.watch(healthServiceProvider).getRecoveryHistory(days: days);
    });

/// Histórico de ambiente (luz + áudio ambiental/fones) — iOS bridge.
final environmentHistoryProvider =
    FutureProvider<List<DailyEnvironmentSnapshot>>((ref) async {
      final healthService = ref.watch(healthServiceProvider);
      await healthService.initialize();
      return healthService.getEnvironmentHistory(days: 14);
    });

/// Histórico de State of Mind do Apple Health (iOS 18+).
final appleStateOfMindHistoryProvider = FutureProvider<List<StateOfMindEntry>>((
  ref,
) async {
  final healthService = ref.watch(healthServiceProvider);
  await healthService.initialize();
  return healthService.getStateOfMindHistory(days: 14);
});

/// Água e atenção plena de outros apps hoje (volta da ponte, DD §9.0).
/// Sem sincronização ligada, não lê nada.
final externalDayIntakeProvider = FutureProvider<ExternalDayIntake>((
  ref,
) async {
  if (!ref.watch(healthSyncEnabledProvider)) return ExternalDayIntake.empty;
  final healthService = ref.watch(healthServiceProvider);
  await healthService.initialize();
  return healthService.getExternalDayIntake(DateTime.now());
});

/// Snapshot de recuperação mais recente
final lastRecoveryProvider = Provider<AsyncValue<DailyRecoverySnapshot?>>((
  ref,
) {
  final historyAsync = ref.watch(recoveryHistoryProvider);
  return historyAsync.whenData((list) => list.isNotEmpty ? list.first : null);
});

/// Snapshot de ambiente mais recente
final lastEnvironmentProvider = Provider<AsyncValue<DailyEnvironmentSnapshot?>>(
  (ref) {
    final historyAsync = ref.watch(environmentHistoryProvider);
    return historyAsync.whenData((list) => list.isNotEmpty ? list.first : null);
  },
);

/// Sono da noite anterior
final lastNightSleepProvider = Provider<AsyncValue<SleepRecord?>>((ref) {
  final historyAsync = ref.watch(sleepHistoryProvider);
  return historyAsync.whenData((list) => list.isNotEmpty ? list.first : null);
});

/// Repositório de Humor e Rotina
final moodRepositoryProvider = Provider<MoodRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return MoodRepository(prefs);
});

/// Notifier para gerenciar a lista de registros de humor
class MoodEntriesNotifier extends StateNotifier<AsyncValue<List<MoodEntry>>> {
  /// Começa com lista vazia (não `loading`) para a UI não ficar presa no
  /// skeleton enquanto o JSON local carrega — o reload preenche em seguida.
  MoodEntriesNotifier(this._ref) : super(const AsyncValue.data([])) {
    loadEntries();
  }

  final Ref _ref;

  MoodRepository get _repository => _ref.read(moodRepositoryProvider);

  Future<void> loadEntries() async {
    try {
      final entries = await _repository.getAllEntries();
      if (!mounted) return;
      state = AsyncValue.data(entries);
    } catch (e, st) {
      if (!mounted) return;
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> addEntry({
    required int valence,
    required EnergyLevel energy,
    required FocusState focus,
    required bool tookMedication,
    required bool sensoryOverload,
    String? note,
    Set<String> emotionLabels = const {},
    Set<IntakeTag> intakeTags = const {},
    DateTime? timestamp,
    DateTime? day,
    bool isDayClosing = false,
  }) async {
    final when = timestamp ?? DateTime.now();
    final prefs = _ref.read(sharedPreferencesProvider);
    final newEntry = MoodEntry(
      id: const Uuid().v4(),
      timestamp: when,
      valence: valence,
      energy: energy,
      focus: focus,
      tookMedication: tookMedication,
      sensoryOverload: sensoryOverload,
      note: note,
      emotionLabels: emotionLabels,
      intakeTags: intakeTags,
      assignedDay: day ?? lumenToday(prefs, now: when),
      isDayClosing: isDayClosing,
    );

    await _repository.addEntry(newEntry);
    // O fechamento vira humor do dia no app Saúde. O de um dia que já passou
    // ("Fechar ontem") fica só no Lumen: a amostra cairia no dia de hoje.
    final pastClosing =
        isDayClosing &&
        !isSameCivilDay(newEntry.day, lumenToday(prefs, now: when));
    if (!pastClosing) {
      await RoutineHealthMirror.mirrorCheckInIfEnabled(
        prefs: prefs,
        healthService: _ref.read(healthServiceProvider),
        syncEnabled: _ref.read(healthSyncEnabledProvider),
        valence: valence,
        emotionLabels: emotionLabels,
        timestamp: newEntry.timestamp,
        kind: isDayClosing
            ? StateOfMindKind.dailyMood
            : StateOfMindKind.momentary,
      );
    }
    await loadEntries();
  }
}

final moodEntriesProvider =
    StateNotifierProvider<MoodEntriesNotifier, AsyncValue<List<MoodEntry>>>((
      ref,
    ) {
      return MoodEntriesNotifier(ref);
    });

/// Provedor de Insights de Correlação entre Sono, Recuperação e Sintomas de TDAH
final correlationInsightsProvider = Provider<List<CorrelationInsight>>((ref) {
  final sleepAsync = ref.watch(sleepHistoryProvider);
  final moodAsync = ref.watch(moodEntriesProvider);
  final recoveryAsync = ref.watch(recoveryHistoryProvider);

  final sleepRecords = sleepAsync.asData?.value ?? [];
  final moodEntries = moodAsync.asData?.value ?? [];
  final recoverySnapshots = recoveryAsync.asData?.value ?? [];

  final l10n = ref.watch(appLocalizationsProvider);
  return CorrelationEngine.analyze(
    sleepRecords: sleepRecords,
    moodEntries: moodEntries,
    recoverySnapshots: recoverySnapshots,
    copy: L10nCorrelationCopy(l10n),
  );
});
