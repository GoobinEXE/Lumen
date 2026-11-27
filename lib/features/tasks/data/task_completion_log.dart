import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/persistence/local_list_store.dart';
import '../domain/task_completion.dart';
import '../domain/task_item.dart';

const taskCompletionsKey = 'noa_task_completions_v1';

/// Histórico de tarefas feitas, para o gráfico da semana. Guarda 120 dias.
class TaskCompletionLog {
  TaskCompletionLog(SharedPreferences prefs)
    : _store = LocalListStore<TaskCompletion>(
        prefs: prefs,
        key: taskCompletionsKey,
        fromMap: TaskCompletion.fromMap,
        toMap: (c) => c.toMap(),
      );

  final LocalListStore<TaskCompletion> _store;

  List<TaskCompletion> readSync() => _store.readSync();

  Future<void> record(TaskItem task, DateTime at) => _store.update((all) {
    final cutoff = at.subtract(const Duration(days: 120));
    return [
      for (final c in all)
        if (c.at.isAfter(cutoff)) c,
      TaskCompletion(taskId: task.id, title: task.title, at: at),
    ];
  });

  /// Desmarcar no mesmo dia tira a última marcação de hoje daquela tarefa.
  Future<void> undoToday(String taskId, DateTime now) => _store.update((all) {
    for (var i = all.length - 1; i >= 0; i--) {
      final c = all[i];
      if (c.taskId == taskId &&
          c.at.year == now.year &&
          c.at.month == now.month &&
          c.at.day == now.day) {
        all.removeAt(i);
        break;
      }
    }
    return all;
  });
}
