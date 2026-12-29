import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/localization/locale_provider.dart';
import '../../../../core/notifications/reminder_level.dart';
import '../../../../integrations/health/health_service.dart';
import '../../data/medication_repository.dart';
import '../../domain/dose_event_merge.dart';
import '../../domain/medication_link.dart';
import '../../domain/medication.dart';
import '../../domain/medication_log.dart';
import '../../service/medication_notification_bus.dart';
import '../../service/medication_reminder_service.dart';
import '../../../../core/providers.dart';
import '../../../../core/time/lumen_day_store.dart';

final medicationReminderServiceProvider = Provider<MedicationReminderService>((
  ref,
) {
  return MedicationReminderService(ref.watch(sharedPreferencesProvider));
});

final medicationRepositoryProvider = Provider<MedicationRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return MedicationRepository(prefs);
});

final medicationsListProvider = FutureProvider<List<Medication>>((ref) async {
  final repo = ref.watch(medicationRepositoryProvider);
  return repo.getMedications();
});

/// Todos os logs de dose, para o export do período. Recarrega quando as doses
/// de hoje mudam (tomar, pular, adiar, ação da notificação).
final medicationLogsHistoryProvider = FutureProvider<List<MedicationLog>>((
  ref,
) async {
  ref.watch(todayMedicationLogsProvider);
  return ref.watch(medicationRepositoryProvider).getAllLogs();
});

final appleHealthMedsAvailableProvider = FutureProvider<bool>((ref) async {
  final health = ref.watch(healthServiceProvider);
  await health.initialize();
  return health.isMedicationsApiAvailable();
});

class TodayMedicationLogsNotifier
    extends StateNotifier<AsyncValue<List<MedicationLog>>> {
  final MedicationRepository _repository;
  final MedicationReminderService _reminderService;
  final Ref _ref;

  /// Os avisos já foram conferidos nesta abertura: daqui em diante a
  /// sincronização não pede permissão.
  bool _checkedSchedule = false;

  TodayMedicationLogsNotifier(
    this._repository,
    this._reminderService,
    this._ref,
  ) : super(const AsyncValue.loading()) {
    MedicationNotificationBus.doseChanged.addListener(_onExternalDose);
    _ref.listen(appLocalizationsProvider, (previous, next) {
      if (previous == null || previous.localeName == next.localeName) return;
      _checkedSchedule = false;
      loadTodayLogs();
    });
    loadTodayLogs();
  }

  @override
  void dispose() {
    MedicationNotificationBus.doseChanged.removeListener(_onExternalDose);
    super.dispose();
  }

  void _onExternalDose() {
    _ref.invalidate(medicationsListProvider);
    loadTodayLogs();
  }

  Future<void> loadTodayLogs() async {
    try {
      await _repository.reload();
      final logs = await _repository.getLogsForPersonDay(
        _ref.read(lumenTodayProvider),
        _ref.read(lumenDayClockProvider),
      );
      if (!mounted) return;
      state = AsyncValue.data(logs);
    } catch (e, st) {
      if (!mounted) return;
      state = AsyncValue.error(e, st);
    }
    if (!mounted) return;
    // Toda carga confere os avisos: dose tomada, pulada ou desfeita, dose do
    // app Saúde, resposta do aviso e volta ao app passam por aqui. Sem
    // mudança, o serviço não reagenda nada.
    final prompt = !_checkedSchedule;
    _checkedSchedule = true;
    try {
      final meds = await _repository.getMedications();
      if (!mounted) return;
      // Não aguardar: fuso/plugin podem nunca completar em teste.
      unawaited(
        _reminderService
            .syncIfNeeded(
              meds,
              _ref.read(appLocalizationsProvider),
              prompt: prompt,
            )
            .catchError((Object e) {
              _checkedSchedule = false;
              debugPrint('[Medications] lembretes: $e');
            }),
      );
    } catch (e) {
      _checkedSchedule = false;
      debugPrint('[Medications] lembretes: $e');
    }
  }

  Future<void> markTaken(String logId) async {
    final now = DateTime.now();
    await _repository.reload();
    await _repository.markAsTaken(logId, now);
    await _reminderService.cancelSnooze(logId);
    // O estoque caiu 1: card, aviso de receita e Estoque leem a lista nova.
    _ref.invalidate(medicationsListProvider);
    // Plano: doses no Health são read-only — não escrevemos de volta.
    await loadTodayLogs();
  }

  Future<void> snooze(
    String logId,
    String medicationName, {
    int minutes = 15,
  }) async {
    await _repository.reload();
    await _repository.snoozeLog(logId, minutes);
    final log = await _repository.logById(logId);
    final l10n = _ref.read(appLocalizationsProvider);
    if (log != null) {
      final scheduled = log.scheduledTime;
      final time =
          '${scheduled.hour.toString().padLeft(2, '0')}:${scheduled.minute.toString().padLeft(2, '0')}';
      final med = (await _repository.getMedications())
          .where((item) => item.id == log.medicationId)
          .firstOrNull;
      await _reminderService.scheduleSnooze(
        l10n: l10n,
        logId: logId,
        medicationId: log.medicationId,
        medicationName: medicationName,
        time: time,
        minutes: minutes,
        level: med?.reminderLevel ?? ReminderLevel.alarm,
        confirm: med?.confirmsDose ?? false,
      );
    }
    await loadTodayLogs();
  }

  /// Desfaz tomada ou pulo marcado por engano. Devolve `true` quando desfez.
  Future<bool> undo(String logId) async {
    await _repository.reload();
    final undone = await _repository.undoDose(logId);
    if (undone) _ref.invalidate(medicationsListProvider);
    await loadTodayLogs();
    return undone;
  }

  Future<void> skip(String logId, String reason) async {
    await _repository.reload();
    await _repository.skipLog(logId, reason);
    await _reminderService.cancelSnooze(logId);
    await loadTodayLogs();
  }

  Future<void> saveMedication(Medication med) async {
    await _repository.saveMedication(med);
    await _syncReminders();
    _ref.invalidate(medicationsListProvider);
    await loadTodayLogs();
  }

  Future<void> deleteMedication(String id) async {
    await _repository.deleteMedication(id);
    await _syncReminders();
    _ref.invalidate(medicationsListProvider);
    await loadTodayLogs();
  }

  Future<void> _syncReminders() async {
    try {
      // O horário pode ter mudado depois de a dose ser tomada: o registro vai
      // para o horário novo antes, e o aviso de hoje continua calado.
      await _repository.getLogsForPersonDay(
        _ref.read(lumenTodayProvider),
        _ref.read(lumenDayClockProvider),
      );
      final meds = await _repository.getMedications();
      await _reminderService.syncAll(meds, _ref.read(appLocalizationsProvider));
      _checkedSchedule = true;
    } catch (e) {
      debugPrint('[Medications] lembretes: $e');
    }
  }

  /// Importa/vincula medicamentos do Apple Health (leitura). Lista vazia na
  /// primeira leitura abre a folha do app Saúde para liberar remédios.
  Future<int> importFromAppleHealth() async {
    final health = _ref.read(healthServiceProvider);
    await health.initialize();
    var remote = await health.readMedications();
    if (remote.isEmpty) {
      await health.requestMedicationsAccess();
      remote = await health.readMedications();
    }
    if (remote.isEmpty) return 0;

    final l10n = _ref.read(appLocalizationsProvider);
    var imported = 0;
    for (final info in remote) {
      if (!info.isActive) continue;
      final existing = await _repository.getMedications();

      final byConcept = existing.where(
        (m) => m.appleConceptId == info.appleConceptId,
      );
      final byName = existing.where(
        (m) =>
            !m.isLinkedToAppleHealth &&
            (m.name.toLowerCase() == info.name.toLowerCase() ||
                (info.nickname != null &&
                    m.name.toLowerCase() == info.nickname!.toLowerCase())),
      );

      Medication med;
      if (byConcept.isNotEmpty) {
        med = byConcept.first.copyWith(
          rxNormCode: info.rxNormCode ?? byConcept.first.rxNormCode,
        );
        await _repository.saveMedication(med);
      } else if (byName.isNotEmpty) {
        med = byName.first.copyWith(
          appleConceptId: info.appleConceptId,
          rxNormCode: info.rxNormCode,
          source: sourceAfterLink(byName.first, linked: true),
        );
        await _repository.saveMedication(med);
        imported++;
      } else {
        med = Medication(
          id: const Uuid().v4(),
          name: info.nickname?.isNotEmpty == true ? info.nickname! : info.name,
          dosage: l10n.defaultDoseFallback,
          shapeIcon: shapeIconForHealthForm(info.form),
          scheduledTimes: const ['08:00'],
          appleConceptId: info.appleConceptId,
          rxNormCode: info.rxNormCode,
          source: MedicationSource.appleHealth,
        );
        await _repository.saveMedication(med);
        imported++;
      }

      await _repository.getLogsForDate(DateTime.now());
      await _mergeHealthDoses(
        health,
        med,
        start: DateTime.now().subtract(const Duration(days: 7)),
        end: DateTime.now(),
      );
    }
    _ref.invalidate(medicationsListProvider);
    await _syncReminders();
    await loadTodayLogs();
    return imported;
  }

  /// Atualiza doses do Health ao abrir a tela (evita dados stale).
  Future<void> refreshAppleHealthDoses() async {
    try {
      final health = _ref.read(healthServiceProvider);
      await health.initialize();
      final available = await health.isMedicationsApiAvailable();
      if (!available) return;
      final meds = await _repository.getMedications();
      final linked = meds
          .where((m) => m.isLinkedToAppleHealth)
          .toList(growable: false);
      if (linked.isEmpty) return;

      // Alinha os horários de hoje antes, para a dose do Saúde cair no slot.
      await _repository.getLogsForDate(DateTime.now());
      final end = DateTime.now();
      final start = end.subtract(const Duration(days: 2));
      for (final med in linked) {
        await _mergeHealthDoses(health, med, start: start, end: end);
      }
      await loadTodayLogs();
    } catch (e) {
      debugPrint('[Medications] refreshAppleHealthDoses: $e');
    }
  }

  /// Lê as doses do app Saúde de um remédio vinculado e grava o merge.
  Future<void> _mergeHealthDoses(
    HealthService health,
    Medication med, {
    required DateTime start,
    required DateTime end,
  }) async {
    final concept = med.appleConceptId;
    if (concept == null || concept.isEmpty) return;
    final events = await health.readDoseEvents(
      appleConceptId: concept,
      start: start,
      end: end,
    );
    if (events.isEmpty) return;
    final existing = (await _repository.getAllLogs())
        .where((log) => log.medicationId == med.id)
        .toList();
    final merge = mergeHealthDoses(
      medicationId: med.id,
      medicationName: '${med.name} ${med.dosage}',
      existing: existing,
      events: [
        for (final event in events)
          HealthDoseRecord(
            status: event.status,
            loggedAt: event.loggedAt,
            scheduledAt: event.scheduledAt,
          ),
      ],
    );
    await _repository.applyHealthDoses(merge);
    for (final log in [...merge.added, ...merge.updated]) {
      if (log.isSettled) await _reminderService.cancelSnooze(log.id);
    }
  }
}

final todayMedicationLogsProvider =
    StateNotifierProvider<
      TodayMedicationLogsNotifier,
      AsyncValue<List<MedicationLog>>
    >((ref) {
      final repo = ref.watch(medicationRepositoryProvider);
      final reminder = ref.watch(medicationReminderServiceProvider);
      return TodayMedicationLogsNotifier(repo, reminder, ref);
    });
