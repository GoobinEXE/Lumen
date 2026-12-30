import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/persistence/sync_ledger.dart';
import '../../../core/providers.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../../integrations/calendar/device_calendar.dart';
import '../../health_sync/data/health_sync_prefs.dart';
import '../../health_sync/service/routine_health_mirror.dart';
import '../../state_of_mind/domain/state_of_mind_entry.dart';
import '../data/routine_repository.dart';
import '../domain/daily_routine_state.dart';
import '../domain/day_state.dart';
import '../domain/routine_snapshot.dart';

final routineRepositoryProvider = Provider<RoutineRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return RoutineRepository(prefs);
});

final deviceCalendarProvider = Provider<DeviceCalendar>((ref) {
  return DeviceCalendar();
});

/// Água e Foco do dia de hoje (o dia da pessoa), como o Dia grava no toque.
final todayDayStateProvider = Provider<DayState>((ref) {
  final repo = ref.watch(routineRepositoryProvider);
  return dayStateFrom(repo.getSnapshotsForDate(ref.watch(lumenTodayProvider)));
});

/// Cards de hoje (check-ins e notas salvas), sem o registro do dia.
final todaySnapshotsProvider = FutureProvider<List<RoutineSnapshot>>((
  ref,
) async {
  final repo = ref.watch(routineRepositoryProvider);
  return routineCards(repo.getSnapshotsForDate(ref.watch(lumenTodayProvider)));
});

/// Cards dos últimos 31 dias, base do export. O registro do dia fica fora.
final recentRoutineSnapshotsProvider = FutureProvider<List<RoutineSnapshot>>((
  ref,
) async {
  final repo = ref.watch(routineRepositoryProvider);
  final start = DateTime.now().subtract(const Duration(days: 31));
  return routineCards(repo.snapshotsSince(start));
});

final markedRoutineDaysProvider = FutureProvider<Set<DateTime>>((ref) async {
  final repo = ref.watch(routineRepositoryProvider);
  return repo.markedDays();
});

/// Contagem de State of Mind vindo do Apple Health. A UI só observa.
final appleHealthStateOfMindCountProvider = FutureProvider<int>((ref) async {
  final repo = ref.watch(routineRepositoryProvider);
  return repo.countAppleHealthStateOfMind();
});

/// Espelha a rotina no Health. O [Ref] lê o SharedPreferences;
/// a tela não declara esse objeto.
Future<void> mirrorSavedRoutine(
  Ref ref, {
  required String snapshotId,
  required DailyRoutineState previous,
  required DailyRoutineState current,
}) {
  return RoutineHealthMirror.mirrorIfEnabled(
    prefs: ref.read(sharedPreferencesProvider),
    healthService: ref.read(healthServiceProvider),
    snapshotId: snapshotId,
    previous: previous,
    current: current,
    syncEnabled: ref.read(healthSyncEnabledProvider),
  );
}

class RoutineHealthMirrorNotifier extends StateNotifier<bool> {
  RoutineHealthMirrorNotifier(this._ref) : super(false);

  /// Espera depois do último toque na água antes de escrever no app de
  /// saúde, para um + seguido de − não deixar copo lá.
  static const Duration waterMirrorDelay = Duration(seconds: 3);

  final Ref _ref;
  Timer? _waterMirrorTimer;
  DateTime? _pendingWaterDay;
  int _pendingWaterGlasses = 0;

  @override
  void dispose() {
    _waterMirrorTimer?.cancel();
    super.dispose();
  }

  /// Toque na água ou no Foco do dia: grava na hora no registro do dia.
  Future<void> mergeDayState({
    int waterDelta = 0,
    String? mainFocusAnchor,
  }) async {
    final repo = _ref.read(routineRepositoryProvider);
    final carrier = await repo.mergeTodayDayState(
      now: DateTime.now(),
      day: _ref.read(lumenTodayProvider),
      waterDelta: waterDelta,
      mainFocusAnchor: mainFocusAnchor,
    );
    _ref.invalidate(todayDayStateProvider);
    if (waterDelta != 0) {
      _scheduleWaterMirror(carrier.day, carrier.waterGlasses);
    }
  }

  void _scheduleWaterMirror(DateTime day, int glasses) {
    if (!_ref.read(healthSyncEnabledProvider)) return;
    _pendingWaterDay = day;
    _pendingWaterGlasses = glasses;
    _waterMirrorTimer?.cancel();
    _waterMirrorTimer = Timer(waterMirrorDelay, flushWaterMirror);
  }

  /// Escreve no app de saúde a água que ainda espera o fim do intervalo.
  Future<void> flushWaterMirror() async {
    _waterMirrorTimer?.cancel();
    _waterMirrorTimer = null;
    final day = _pendingWaterDay;
    if (day == null) return;
    _pendingWaterDay = null;
    await RoutineHealthMirror.mirrorWaterTotalIfEnabled(
      prefs: _ref.read(sharedPreferencesProvider),
      healthService: _ref.read(healthServiceProvider),
      date: day,
      glasses: _pendingWaterGlasses,
      syncEnabled: _ref.read(healthSyncEnabledProvider),
    );
  }

  Future<void> mirror({
    required String snapshotId,
    required DailyRoutineState previous,
    required DailyRoutineState current,
  }) {
    return mirrorSavedRoutine(
      _ref,
      snapshotId: snapshotId,
      previous: previous,
      current: current,
    );
  }

  Future<void> saveSnapshot(RoutineSnapshot snapshot) async {
    final repo = _ref.read(routineRepositoryProvider);
    await flushWaterMirror();
    await repo.appendSnapshot(snapshot);
    final current = snapshot.toRoutineState();
    final previous = DailyRoutineState(
      date: current.date,
      microHabits: current.microHabits,
    );
    await mirror(snapshotId: snapshot.id, previous: previous, current: current);
    await _writeCalendarEvent(repo, snapshot);
    _ref.invalidate(todayDayStateProvider);
    _ref.invalidate(todaySnapshotsProvider);
    _ref.invalidate(recentRoutineSnapshotsProvider);
    _ref.invalidate(markedRoutineDaysProvider);
    _ref.invalidate(appleHealthStateOfMindCountProvider);
  }

  /// Funde o State of Mind do dia no snapshot canônico (merge in-place no
  /// último snapshot ou cria um mínimo) sem a UI tocar no SharedPreferences.
  /// Usado pelo quick check-in para que o SoM rápido seja a mesma fonte
  /// emocional da aba Dia. Retorna o snapshot resultante.
  Future<RoutineSnapshot> mergeTodayStateOfMind(StateOfMindEntry entry) async {
    final repo = _ref.read(routineRepositoryProvider);
    final snapshot = await repo.mergeTodayStateOfMind(
      entry,
      day: _ref.read(lumenTodayProvider),
    );
    _ref.invalidate(todaySnapshotsProvider);
    _ref.invalidate(recentRoutineSnapshotsProvider);
    _ref.invalidate(markedRoutineDaysProvider);
    _ref.invalidate(appleHealthStateOfMindCountProvider);
    return snapshot;
  }

  Future<void> _writeCalendarEvent(
    RoutineRepository repo,
    RoutineSnapshot snapshot,
  ) async {
    final prefs = _ref.read(sharedPreferencesProvider);
    if (snapshot.calendarEventId != null ||
        SyncLedger.contains(prefs, SyncLedger.calendarSnapshots, snapshot.id)) {
      return;
    }
    final l10n = _ref.read(appLocalizationsProvider);
    final calendar = _ref.read(deviceCalendarProvider);
    final eventId = await calendar.createRoutineEvent(
      prefs: prefs,
      title: routineCalendarTitle(l10n, snapshot),
      start: snapshot.savedAt,
      notes: routineCalendarNotes(l10n, snapshot),
    );
    if (eventId == null || eventId.isEmpty) return;
    await SyncLedger.remember(prefs, SyncLedger.calendarSnapshots, snapshot.id);
    await repo.setCalendarEventId(
      savedAt: snapshot.savedAt,
      day: snapshot.day,
      snapshotId: snapshot.id,
      eventId: eventId,
    );
  }
}

final routineHealthMirrorProvider =
    StateNotifierProvider<RoutineHealthMirrorNotifier, bool>((ref) {
      return RoutineHealthMirrorNotifier(ref);
    });
