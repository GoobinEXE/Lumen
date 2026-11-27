import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers.dart';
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
/// abre um card do dia com o SoM, a água, o Foco e as tarefas feitas.
Future<void> saveCheckIn(WidgetRef ref, CheckInDraft checkIn) async {
  final savedAt = DateTime.now();
  // A dose entra antes do card, para Remédios e o card verem a mesma coisa.
  final doseLogId = checkIn.markDoseLogId;
  if (doseLogId != null) {
    await ref.read(todayMedicationLogsProvider.notifier).markTaken(doseLogId);
  }
  await ref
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
      );
  // SoM do card usa o mesmo timestamp do MoodEntry → ledger evita espelho duplo.
  final card = _captureDayCard(
    ref,
    savedAt: savedAt,
    stateOfMind: checkIn.toStateOfMind(timestamp: savedAt),
    tookMedication: checkIn.tookMedication,
  );
  await ref.read(routineHealthMirrorProvider.notifier).saveSnapshot(card);
}

/// Salva Fechamento e pauta como um card do dia, sem check-in.
Future<void> saveRoutineNote(
  WidgetRef ref, {
  required String eveningReflection,
  required String therapistNotes,
}) async {
  final card = _captureDayCard(
    ref,
    savedAt: DateTime.now(),
    eveningReflection: eveningReflection.trim(),
    therapistNotes: therapistNotes.trim(),
  );
  await ref.read(routineHealthMirrorProvider.notifier).saveSnapshot(card);
}

RoutineSnapshot _captureDayCard(
  WidgetRef ref, {
  required DateTime savedAt,
  StateOfMindEntry? stateOfMind,
  bool tookMedication = false,
  String eveningReflection = '',
  String? therapistNotes,
}) {
  final tasks = ref.read(tasksListProvider).value ?? const [];
  final taskRepo = ref.read(taskRepositoryProvider);
  final day = ref.read(todayDayStateProvider);
  final todayTitles = tasks
      .where((task) => TaskPeriod.appliesOn(task, savedAt))
      .map((task) => task.title);
  final draft = DailyRoutineState(
    date: DateTime(savedAt.year, savedAt.month, savedAt.day),
    mainFocusAnchor: resolveDayFocus(day.mainFocusAnchor, todayTitles),
    stateOfMind: stateOfMind,
    eveningReflection: eveningReflection,
    microHabits: taskRepo.titles(tasks),
    completedHabits: taskRepo.completedTitles(tasks, savedAt),
    waterGlasses: day.waterGlasses,
    tookPrescribedMedication: tookMedication,
    therapistNotes: therapistNotes,
  );
  return RoutineSnapshot.capture(
    id: const Uuid().v4(),
    savedAt: savedAt,
    draft: draft,
  );
}
