import 'package:flutter/foundation.dart';

/// Pedidos de UI vindos da notificação de tarefa, fora do Riverpod.
class TaskNotificationBus {
  TaskNotificationBus._();

  static final ValueNotifier<int> openRoutine = ValueNotifier<int>(0);
  static final ValueNotifier<int> tasksChanged = ValueNotifier<int>(0);

  /// Abre a aba Dia na raiz, onde a tarefa do aviso está no checklist.
  static void requestOpenRoutine() {
    openRoutine.value++;
  }

  static void notifyTasksChanged() {
    tasksChanged.value++;
  }
}
