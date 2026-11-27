/// Uma vez em que a pessoa abriu o Des-Trava. `completed` marca quando os 60 s
/// chegaram a zero; abrir e fechar também conta, sem cobrança.
class UnstuckSession {
  const UnstuckSession({
    required this.id,
    required this.startedAt,
    this.completed = false,
  });

  final String id;
  final DateTime startedAt;
  final bool completed;

  UnstuckSession copyWith({bool? completed}) => UnstuckSession(
    id: id,
    startedAt: startedAt,
    completed: completed ?? this.completed,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'startedAt': startedAt.toIso8601String(),
    'completed': completed,
  };

  static UnstuckSession? fromMap(Map<String, dynamic> map) {
    final id = map['id'];
    final at = DateTime.tryParse('${map['startedAt']}');
    if (id is! String || at == null) return null;
    return UnstuckSession(
      id: id,
      startedAt: at,
      completed: map['completed'] == true,
    );
  }
}

/// Quantas vezes o Des-Trava abriu nos últimos 7 dias civis (hoje incluso).
int unstuckUsesThisWeek(List<UnstuckSession> sessions, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final since = today.subtract(const Duration(days: 6));
  return sessions.where((s) => !s.startedAt.isBefore(since)).length;
}
