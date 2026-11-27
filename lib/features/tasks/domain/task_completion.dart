/// Uma tarefa marcada como feita, com a hora (TSK06).
class TaskCompletion {
  const TaskCompletion({
    required this.taskId,
    required this.title,
    required this.at,
  });

  final String taskId;
  final String title;
  final DateTime at;

  Map<String, dynamic> toMap() => {
    'taskId': taskId,
    'title': title,
    'at': at.toIso8601String(),
  };

  static TaskCompletion? fromMap(Map<String, dynamic> map) {
    final id = map['taskId'];
    final at = DateTime.tryParse('${map['at']}');
    if (id is! String || at == null) return null;
    return TaskCompletion(taskId: id, title: '${map['title'] ?? ''}', at: at);
  }
}

/// Tarefas feitas por dia civil, dos [days] dias até hoje (o último é hoje).
List<int> completionsPerDay(
  List<TaskCompletion> all,
  DateTime now, {
  int days = 7,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final counts = List<int>.filled(days, 0);
  for (final c in all) {
    final day = DateTime(c.at.year, c.at.month, c.at.day);
    final back = today.difference(day).inDays;
    if (back >= 0 && back < days) counts[days - 1 - back]++;
  }
  return counts;
}
