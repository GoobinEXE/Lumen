import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/time/civil_day.dart';
import '../../../core/time/lumen_day.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../../integrations/health/models/sleep_record.dart';
import '../../calendar/presentation/day_digest_providers.dart';
import '../../check_in_reminders/data/check_in_reminder_prefs.dart';
import '../../medications/domain/medication.dart';
import '../../medications/domain/medication_catalog.dart';
import '../../medications/domain/medication_log.dart';
import '../../medications/presentation/providers/medication_providers.dart';
import '../../routine_mood/domain/mood_entry.dart';
import '../../routine_mood/presentation/routine_providers.dart';
import '../../sleep_analytics/presentation/pattern_providers.dart';
import '../data/energy_view_prefs.dart';
import '../domain/energy_filter.dart';
import '../domain/energy_period.dart';
import '../domain/energy_view.dart';

/// Ordem e blocos ocultos da tela, com o último período.
final energyViewProvider =
    StateNotifierProvider<EnergyViewNotifier, EnergyView>(
      EnergyViewNotifier.new,
    );

class EnergyViewNotifier extends StateNotifier<EnergyView> {
  EnergyViewNotifier(this._ref)
    : super(readEnergyView(_ref.read(sharedPreferencesProvider)));

  final Ref _ref;

  Future<void> save(EnergyView next) {
    state = next;
    return writeEnergyView(_ref.read(sharedPreferencesProvider), next);
  }
}

/// Filtros da tela aberta. Não ficam salvos: um filtro esquecido esconderia
/// check-ins na próxima visita.
final energyFilterProvider = StateProvider.autoDispose<EnergyFilter>(
  (ref) => const EnergyFilter(),
);

/// Janela em dias que cobre [start] até [today], nos tamanhos que a leitura de
/// sono já usa em Seus padrões. Antes disso não há sono na tela.
int sleepWindowFor(DateTime start, DateTime today) {
  // Uma noite a mais: a que começou antes do primeiro dia.
  final needed = civilDaysBetween(start, today) + 2;
  return const [
    kHealthHistoryDays,
    30,
    90,
    180,
    365,
  ].firstWhere((days) => days >= needed, orElse: () => 365);
}

final energySleepProvider = Provider.autoDispose
    .family<AsyncValue<List<SleepRecord>>, int>(
      (ref, days) => ref
          .watch(patternHealthProvider(days))
          .whenData((health) => health.sleep),
    );

/// Horas dormidas por dia do despertar. Com mais de um registro no dia, vale
/// o mais longo.
Map<String, double> sleepHoursByDay(List<SleepRecord> records) {
  final hours = <String, double>{};
  for (final record in records) {
    if (record.totalSleep <= Duration.zero) continue;
    final key = civilDayKey(record.date);
    final known = hours[key];
    if (known == null || record.totalHours > known) {
      hours[key] = record.totalHours;
    }
  }
  return hours;
}

/// Janelas (tomada, fim do efeito). Só remédio do catálogo que age por dose
/// tem janela; livre e contínuo não.
List<(DateTime, DateTime)> doseWindowsOf(
  List<MedicationLog> logs,
  List<Medication> meds,
) {
  final hoursById = {
    for (final med in meds)
      if (med.effectModel == EffectModel.doseWindow &&
          med.catalogEntry?.doseProfile?.duration != null &&
          med.effectDurationHours > 0)
        med.id: med.effectDurationHours,
  };
  return [
    for (final log in logs)
      if (log.takenAt case final taken?)
        if (hoursById[log.medicationId] case final hours?)
          (taken, taken.add(Duration(hours: hours))),
  ];
}

final energyDoseWindowsProvider =
    Provider.autoDispose<List<(DateTime, DateTime)>>(
      (ref) => doseWindowsOf(
        ref.watch(medicationLogsHistoryProvider).valueOrNull ?? const [],
        ref.watch(medicationsListProvider).valueOrNull ?? const [],
      ),
    );

/// Dias com alguma dose tomada. A dose agendada para a madrugada é da noite
/// anterior, como na aba Remédios.
Set<String> doseDaysOf(List<MedicationLog> logs, LumenDayClock clock) => {
  for (final log in logs)
    if (log.isTaken)
      civilDayKey(
        clock.isNightClock(
              log.scheduledTime.hour * 60 + log.scheduledTime.minute,
            )
            ? EnergyPeriod.addDays(log.scheduledTime, -1)
            : log.scheduledTime,
      ),
};

final energyDoseDaysProvider = Provider.autoDispose<Set<String>>(
  (ref) => doseDaysOf(
    ref.watch(medicationLogsHistoryProvider).valueOrNull ?? const [],
    ref.watch(lumenDayClockProvider),
  ),
);

/// Apaga o check-in e o card que ele abriu no Dia. A cópia que já foi para o
/// app Saúde ou para o calendário do celular fica lá. Devolve `false` quando
/// nada foi apagado.
Future<bool> deleteCheckIn(ProviderContainer container, MoodEntry entry) async {
  final deleted = await container
      .read(moodRepositoryProvider)
      .deleteEntry(entry.id);
  if (!deleted) return false;
  await container
      .read(routineRepositoryProvider)
      .removeCheckInCard(day: entry.day, timestamp: entry.timestamp);
  container
    ..invalidate(todayDayStateProvider)
    ..invalidate(todaySnapshotsProvider)
    ..invalidate(recentRoutineSnapshotsProvider)
    ..invalidate(markedRoutineDaysProvider);
  await _refreshCheckIns(container);
  // O lembrete pulado por causa deste check-in volta para a fila.
  container.read(checkInReminderSettingsProvider.notifier).sync().ignore();
  return true;
}

/// Troca energia, foco, sobrecarga e nota. Humor e palavras ficam de fora:
/// também estão no card do dia e, às vezes, no app Saúde, que não aceita
/// correção.
Future<bool> editCheckIn(
  ProviderContainer container,
  MoodEntry entry, {
  required EnergyLevel energy,
  required FocusState focus,
  required bool sensoryOverload,
  required String note,
}) async {
  final trimmed = note.trim();
  final saved = await container
      .read(moodRepositoryProvider)
      .updateEntry(
        MoodEntry.fromMap({
          ...entry.toMap(),
          'energy': energy.name,
          'focus': focus.name,
          'sensoryOverload': sensoryOverload,
          'note': trimmed.isEmpty ? null : trimmed,
        }),
      );
  if (saved) await _refreshCheckIns(container);
  return saved;
}

Future<void> _refreshCheckIns(ProviderContainer container) {
  container
    ..invalidate(dayDigestProvider)
    ..invalidate(markedHistoryDaysProvider);
  return container.read(moodEntriesProvider.notifier).loadEntries();
}
