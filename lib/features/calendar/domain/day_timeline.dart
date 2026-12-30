import '../../calm/domain/calm_session.dart';
import '../../hyperfocus_expenses/domain/hyperfocus_expense.dart';
import '../../unstuck_assistant/domain/unstuck_session.dart';
import 'day_digest.dart';
import 'device_calendar_event.dart';

/// Tipos de evento do Raio-X do dia (DD §7, DayTimelineEvent).
enum TimelineEventType {
  sleepWake,
  medicationDose,
  calendarEvent,
  taskCompleted,
  moodCheckin,
  unstuckTriggered,
  calmSession,
  impulseExpense,
}

/// Um ponto da linha de 24 h. `title` e `detail` são dados crus (nome do
/// remédio, título do compromisso, valor); a tela monta a frase pelo tipo.
class DayTimelineEvent {
  const DayTimelineEvent({
    required this.id,
    required this.timestamp,
    required this.eventType,
    this.title = '',
    this.detail,
    this.end,
    this.value,
  });

  final String id;
  final DateTime timestamp;
  final TimelineEventType eventType;
  final String title;
  final String? detail;

  /// Fim, quando o evento tem duração (compromisso do aparelho).
  final DateTime? end;

  /// Número do evento: humor (1–5) no check-in, valor no gasto.
  final num? value;

  /// Ícone temático, pelo nome do tipo (a tela resolve em `AppIcons`).
  String get icon => eventType.name;
}

/// Monta a linha do dia em ordem de hora, só com o que foi registrado ou lido.
/// Compromissos que o próprio Lumen criou (cards do dia) ficam de fora para
/// não aparecer duas vezes.
List<DayTimelineEvent> buildDayTimeline({
  required DayDigest digest,
  List<DeviceCalendarEvent> deviceEvents = const [],
  DateTime? wakeTime,
  List<UnstuckSession> unstuckSessions = const [],
  List<CalmSession> calmSessions = const [],
  List<HyperfocusExpense> expenses = const [],
}) {
  final day = digest.day;
  bool inDay(DateTime at) => DayDigest.sameCivilDay(at, day);
  final ownEventIds = {
    for (final s in digest.snapshots)
      if (s.calendarEventId != null) s.calendarEventId!,
  };

  final events = <DayTimelineEvent>[
    if (wakeTime != null && inDay(wakeTime))
      DayTimelineEvent(
        id: 'wake',
        timestamp: wakeTime,
        eventType: TimelineEventType.sleepWake,
      ),
    // As doses do digest já vêm do dia do Lumen (a dose das 00:30 antes de
    // dormir fica no dia anterior), então não passam pelo filtro civil.
    for (final log in digest.medicationLogs)
      if (log.isTaken && log.takenAt != null)
        DayTimelineEvent(
          id: 'dose_${log.id}',
          timestamp: log.takenAt!,
          eventType: TimelineEventType.medicationDose,
          title: log.medicationName,
        ),
    for (final entry in digest.checkIns)
      DayTimelineEvent(
        id: 'mood_${entry.id}',
        timestamp: entry.timestamp,
        eventType: TimelineEventType.moodCheckin,
        value: entry.valence,
        detail: entry.focus.name,
      ),
    for (final event in deviceEvents)
      if (!ownEventIds.contains(event.id) &&
          !event.allDay &&
          (inDay(event.start) || inDay(event.end)))
        DayTimelineEvent(
          id: 'cal_${event.id}_${event.start.millisecondsSinceEpoch}',
          timestamp: event.start,
          end: event.end,
          eventType: TimelineEventType.calendarEvent,
          title: event.title,
          detail: event.calendarName,
        ),
    for (final s in unstuckSessions)
      if (DayDigest.sameCivilDay(s.day, day))
        DayTimelineEvent(
          id: 'unstuck_${s.id}',
          timestamp: s.startedAt,
          eventType: TimelineEventType.unstuckTriggered,
          value: s.completed ? 1 : 0,
          detail: s.context?.name,
        ),
    for (final s in calmSessions)
      if (DayDigest.sameCivilDay(s.day, day))
        DayTimelineEvent(
          id: 'calm_${s.id}',
          timestamp: s.startedAt,
          eventType: TimelineEventType.calmSession,
          title: s.technique.name,
          detail: s.answer?.name,
        ),
    // Compra sem hora fica fora da linha por hora (untimedExpensesOn).
    for (final e in expenses)
      if (e.occurredAt != null && DayDigest.sameCivilDay(e.day, day))
        DayTimelineEvent(
          id: 'expense_${e.id}',
          timestamp: e.occurredAt!,
          eventType: TimelineEventType.impulseExpense,
          title: e.title,
          value: e.estimatedCost,
        ),
  ];
  events.sort((a, b) => a.timestamp.compareTo(b.timestamp));
  return events;
}

/// Compromissos de dia inteiro do aparelho, que não entram na linha por hora.
List<DeviceCalendarEvent> allDayEventsOn(
  List<DeviceCalendarEvent> events,
  DateTime day,
) {
  final start = DateTime(day.year, day.month, day.day);
  final end = start.add(const Duration(days: 1));
  return [
    for (final e in events)
      if (e.allDay && e.start.isBefore(end) && e.end.isAfter(start)) e,
  ];
}

/// Gastos do dia sem hora da compra, que ficam no topo da linha.
List<HyperfocusExpense> untimedExpensesOn(
  List<HyperfocusExpense> expenses,
  DateTime day,
) => [
  for (final e in expenses)
    if (e.occurredAt == null && DayDigest.sameCivilDay(e.day, day)) e,
];
