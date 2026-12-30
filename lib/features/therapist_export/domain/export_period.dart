import '../../routine_mood/domain/mood_entry.dart';

/// Itens dos últimos [periodDays] contados a partir de [now]. Mesmo corte na
/// Pasta clínica e na pré-visualização do PDF.
List<T> datedInPeriod<T>(
  List<T> items,
  DateTime Function(T item) dateOf, {
  required DateTime now,
  required int periodDays,
}) {
  final start = now.subtract(Duration(days: periodDays));
  return items.where((item) => !dateOf(item).isBefore(start)).toList();
}

/// Check-in como sai no export: sem a nota livre.
MoodEntry moodEntryForExport(MoodEntry entry) {
  return MoodEntry(
    id: entry.id,
    timestamp: entry.timestamp,
    valence: entry.valence,
    energy: entry.energy,
    focus: entry.focus,
    tookMedication: entry.tookMedication,
    sensoryOverload: entry.sensoryOverload,
    emotionLabels: entry.emotionLabels,
    emotionSource: entry.emotionSource,
    assignedDay: entry.assignedDay,
    isDayClosing: entry.isDayClosing,
  );
}
