import '../../../core/time/civil_day.dart';
import 'calm_technique.dart';

/// Resposta opcional a "Como você está agora?".
enum CalmAnswer {
  better,
  same,
  worse;

  static CalmAnswer? fromName(Object? raw) {
    for (final value in values) {
      if (value.name == raw) return value;
    }
    return null;
  }
}

/// Uma vez em que a pessoa usou o Acalmar agora. Fica no aparelho e fora do
/// PDF, do WhatsApp e do card.
class CalmSession {
  const CalmSession({
    required this.id,
    required this.startedAt,
    required this.technique,
    this.assignedDay,
    this.completed = false,
    this.answer,
  });

  final String id;
  final DateTime startedAt;
  final CalmTechnique technique;

  /// Dia do Lumen do início.
  final DateTime? assignedDay;
  final bool completed;
  final CalmAnswer? answer;

  DateTime get day => civilDay(assignedDay ?? startedAt);

  CalmSession copyWith({bool? completed, CalmAnswer? answer}) => CalmSession(
    id: id,
    startedAt: startedAt,
    technique: technique,
    assignedDay: assignedDay,
    completed: completed ?? this.completed,
    answer: answer ?? this.answer,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'startedAt': startedAt.toIso8601String(),
    if (assignedDay != null) 'day': civilDayKey(assignedDay!),
    'technique': technique.name,
    'completed': completed,
    if (answer != null) 'answer': answer!.name,
  };

  static CalmSession? fromMap(Map<String, dynamic> map) {
    final id = map['id'];
    final at = DateTime.tryParse('${map['startedAt']}');
    final technique = CalmTechnique.fromName(map['technique']);
    if (id is! String || at == null || technique == null) return null;
    return CalmSession(
      id: id,
      startedAt: at,
      technique: technique,
      assignedDay: DateTime.tryParse('${map['day'] ?? ''}'),
      completed: map['completed'] == true,
      answer: CalmAnswer.fromName(map['answer']),
    );
  }
}
