import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers.dart';
import '../../../core/time/civil_day.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../check_in_reminders/data/check_in_reminder_prefs.dart';
import '../../medications/presentation/providers/medication_providers.dart';
import '../../state_of_mind/domain/state_of_mind_entry.dart';
import '../../tasks/domain/task_period.dart';
import '../../tasks/presentation/task_providers.dart';
import '../domain/daily_routine_state.dart';
import '../domain/day_state.dart';
import '../domain/routine_snapshot.dart';
import 'check_in_form.dart';
import 'routine_providers.dart';

/// Salva um Check-in da gaveta: marca a dose devida, grava o `MoodEntry` e
/// abre um card do dia com o SoM, a água, o Foco e as tarefas feitas. Depois
/// replaneja os lembretes: o que chegaria logo em seguida sai da fila.
Future<void> saveCheckIn(WidgetRef ref, CheckInDraft checkIn) async {
  // A gaveta pode fechar antes do fim, e o `ref` vai junto com ela.
  final container = ProviderScope.containerOf(ref.context, listen: false);
  final savedAt = DateTime.now();
  // O dia da pessoa: de madrugada, antes de dormir, ainda é o dia anterior.
  final day = container.read(lumenTodayProvider);
  // A dose entra antes do card, para Remédios e o card verem a mesma coisa.
  final doseLogId = checkIn.markDoseLogId;
  if (doseLogId != null) {
    await container
        .read(todayMedicationLogsProvider.notifier)
        .markTaken(doseLogId);
  }
  await container
      .read(moodEntriesProvider.notifier)
      .addEntry(
        valence: checkIn.valence,
        energy: checkIn.energy,
        focus: checkIn.focus,
        tookMedication: checkIn.tookMedication,
        sensoryOverload: checkIn.sensoryOverload,
        note: checkIn.note.isEmpty ? null : checkIn.note,
        emotionLabels: checkIn.emotionLabels,
        intakeTags: checkIn.intakeTags,
        timestamp: savedAt,
        day: day,
      );
  // SoM do card usa o mesmo timestamp do MoodEntry → ledger evita espelho duplo.
  final card = _captureDayCard(
    container,
    savedAt: savedAt,
    day: day,
    stateOfMind: checkIn.toStateOfMind(timestamp: savedAt),
    tookMedication: checkIn.tookMedication,
  );
  await container.read(routineHealthMirrorProvider.notifier).saveSnapshot(card);
  // Sem await: o plugin de aviso, o fuso ou o pedido de permissão podem
  // demorar, e a gaveta já tem tudo gravado.
  unawaited(
    container
        .read(checkInReminderSettingsProvider.notifier)
        .sync()
        .catchError((Object e) => debugPrint('[CheckInReminder] $e')),
  );
}

/// Salva o check-in que fecha [day]. O fechamento de hoje também abre um
/// card do dia, com o humor do dia inteiro; o de um dia que já passou
/// ("Fechar ontem") grava só o check-in, porque água e tarefas de hoje não
/// são daquele dia. Depois replaneja os lembretes: o dia fechado sai da fila.
Future<void> saveDayClosing(
  WidgetRef ref,
  CheckInDraft checkIn, {
  required DateTime day,
}) async {
  final container = ProviderScope.containerOf(ref.context, listen: false);
  final savedAt = DateTime.now();
  await container
      .read(moodEntriesProvider.notifier)
      .addEntry(
        valence: checkIn.valence,
        energy: checkIn.energy,
        focus: checkIn.focus,
        tookMedication: false,
        sensoryOverload: checkIn.sensoryOverload,
        note: checkIn.note.isEmpty ? null : checkIn.note,
        emotionLabels: checkIn.emotionLabels,
        intakeTags: checkIn.intakeTags,
        timestamp: savedAt,
        day: day,
        isDayClosing: true,
      );
  if (isSameCivilDay(day, container.read(lumenTodayProvider))) {
    final card = _captureDayCard(
      container,
      savedAt: savedAt,
      day: day,
      stateOfMind: checkIn.toStateOfMind(
        timestamp: savedAt,
        kind: StateOfMindKind.dailyMood,
      ),
    );
    await container
        .read(routineHealthMirrorProvider.notifier)
        .saveSnapshot(card);
  }
  await container.read(checkInReminderSettingsProvider.notifier).sync();
}

/// Salva Fechamento e pauta como um card do dia, sem check-in.
Future<void> saveRoutineNote(
  WidgetRef ref, {
  required String eveningReflection,
  required String therapistNotes,
}) async {
  final container = ProviderScope.containerOf(ref.context, listen: false);
  final card = _captureDayCard(
    container,
    savedAt: DateTime.now(),
    day: container.read(lumenTodayProvider),
    eveningReflection: eveningReflection.trim(),
    therapistNotes: therapistNotes.trim(),
  );
  await container.read(routineHealthMirrorProvider.notifier).saveSnapshot(card);
}

RoutineSnapshot _captureDayCard(
  ProviderContainer container, {
  required DateTime savedAt,
  required DateTime day,
  StateOfMindEntry? stateOfMind,
  bool tookMedication = false,
  String eveningReflection = '',
  String? therapistNotes,
}) {
  final tasks = container.read(tasksListProvider).value ?? const [];
  final taskRepo = container.read(taskRepositoryProvider);
  final dayState = container.read(todayDayStateProvider);
  final todayTitles = tasks
      .where((task) => TaskPeriod.appliesOn(task, day))
      .map((task) => task.title);
  final draft = DailyRoutineState(
    date: day,
    mainFocusAnchor: resolveDayFocus(dayState.mainFocusAnchor, todayTitles),
    stateOfMind: stateOfMind,
    eveningReflection: eveningReflection,
    microHabits: taskRepo.titles(tasks),
    completedHabits: taskRepo.completedTitles(tasks, day),
    waterGlasses: dayState.waterGlasses,
    tookPrescribedMedication: tookMedication,
    therapistNotes: therapistNotes,
  );
  return RoutineSnapshot.capture(
    id: const Uuid().v4(),
    savedAt: savedAt,
    draft: draft,
    day: day,
  );
}
