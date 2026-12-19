import '../../../core/time/civil_day.dart';

/// Uma tarefa marcada como feita, com a hora (TSK06).
class TaskCompletion {
  const TaskCompletion({
    required this.taskId,
    required this.title,
    required this.at,
    this.assignedDay,
  });

  final String taskId;
  final String title;
  final DateTime at;

  /// Dia da pessoa em que a tarefa foi feita (vira no sono). Marcação de
  /// antes do campo usa o dia do relógio de [at].
  final DateTime? assignedDay;

  DateTime get day => civilDay(assignedDay ?? at);

  Map<String, dynamic> toMap() => {
    'taskId': taskId,
    'title': title,
    'at': at.toIso8601String(),
    if (assignedDay != null) 'day': civilDayKey(assignedDay!),
  };

  static TaskCompletion? fromMap(Map<String, dynamic> map) {
    final id = map['taskId'];
    final at = DateTime.tryParse('${map['at']}');
    if (id is! String || at == null) return null;
    return TaskCompletion(
      taskId: id,
      title: '${map['title'] ?? ''}',
      at: at,
      assignedDay: DateTime.tryParse('${map['day'] ?? ''}'),
    );
  }
}

/// Tarefas feitas por dia da pessoa, dos [days] dias até [today] (o último é
/// hoje).
List<int> completionsPerDay(
  List<TaskCompletion> all,
  DateTime today, {
  int days = 7,
}) {
  final base = civilDay(today);
  final counts = List<int>.filled(days, 0);
  for (final c in all) {
    final back = civilDaysBetween(c.day, base);
    if (back >= 0 && back < days) counts[days - 1 - back]++;
  }
  return counts;
}
