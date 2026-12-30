/// Nível do aviso, igual para remédio e tarefa.
///
/// [storageKey] guarda o valor JSON antigo de `TaskAlertStyle`, então as
/// tarefas salvas leem o mesmo nível sem migração.
enum ReminderLevel {
  /// Aviso comum do sistema.
  notification('notification'),

  /// Topo da tela com som; Android usa o volume de alarme.
  highlighted('alarm'),

  /// Alarme do sistema: tela cheia, toca até a pessoa responder.
  alarm('insistent');

  const ReminderLevel(this.storageKey);

  final String storageKey;

  bool get atLeastHighlighted => this != ReminderLevel.notification;

  static ReminderLevel fromStorage(
    String? raw, {
    ReminderLevel fallback = ReminderLevel.notification,
  }) {
    for (final value in ReminderLevel.values) {
      if (value.storageKey == raw) return value;
    }
    return fallback;
  }
}
