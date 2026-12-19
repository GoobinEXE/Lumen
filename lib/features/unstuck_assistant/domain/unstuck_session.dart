import '../../../core/time/civil_day.dart';

/// Uma vez em que a pessoa abriu o Des-Trava. `completed` marca quando os 60 s
/// chegaram a zero; abrir e fechar também conta, sem cobrança.
class UnstuckSession {
  const UnstuckSession({
    required this.id,
    required this.startedAt,
    this.completed = false,
    this.assignedDay,
  });

  final String id;
  final DateTime startedAt;
  final bool completed;

  /// Dia do Lumen da abertura. Registro antigo usa o dia civil de [startedAt].
  final DateTime? assignedDay;

  DateTime get day => civilDay(assignedDay ?? startedAt);

  UnstuckSession copyWith({bool? completed}) => UnstuckSession(
    id: id,
    startedAt: startedAt,
    completed: completed ?? this.completed,
    assignedDay: assignedDay,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'startedAt': startedAt.toIso8601String(),
    'completed': completed,
    if (assignedDay != null) 'day': civilDayKey(assignedDay!),
  };

  static UnstuckSession? fromMap(Map<String, dynamic> map) {
    final id = map['id'];
    final at = DateTime.tryParse('${map['startedAt']}');
    if (id is! String || at == null) return null;
    return UnstuckSession(
      id: id,
      startedAt: at,
      completed: map['completed'] == true,
      assignedDay: DateTime.tryParse('${map['day'] ?? ''}'),
    );
  }
}

/// Quantas vezes o Des-Trava abriu nos últimos 7 dias do Lumen, contando
/// [today].
int unstuckUsesThisWeek(List<UnstuckSession> sessions, DateTime today) {
  final base = civilDay(today);
  return sessions.where((s) {
    final back = civilDaysBetween(s.day, base);
    return back >= 0 && back < 7;
  }).length;
}
