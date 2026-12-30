import '../../../core/time/civil_day.dart';
import 'unstuck_context.dart';

/// Uma vez em que a pessoa abriu o Des-Trava. `completed` marca quando os 60 s
/// chegaram a zero; abrir e fechar também conta, sem cobrança.
class UnstuckSession {
  const UnstuckSession({
    required this.id,
    required this.startedAt,
    this.completed = false,
    this.assignedDay,
    this.context,
  });

  final String id;
  final DateTime startedAt;
  final bool completed;

  /// Dia do Lumen da abertura. Registro antigo usa o dia civil de [startedAt].
  final DateTime? assignedDay;

  /// Situação dos passos usados. Registro antigo e gaveta fechada sem escolha
  /// ficam sem ela.
  final UnstuckContext? context;

  DateTime get day => civilDay(assignedDay ?? startedAt);

  UnstuckSession copyWith({bool? completed, UnstuckContext? context}) =>
      UnstuckSession(
        id: id,
        startedAt: startedAt,
        completed: completed ?? this.completed,
        assignedDay: assignedDay,
        context: context ?? this.context,
      );

  Map<String, dynamic> toMap() => {
    'id': id,
    'startedAt': startedAt.toIso8601String(),
    'completed': completed,
    if (assignedDay != null) 'day': civilDayKey(assignedDay!),
    if (context != null) 'context': context!.name,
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
      context: UnstuckContext.fromName(map['context']),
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
