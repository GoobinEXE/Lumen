/// Compromisso lido do calendário do aparelho (EventKit / CalendarContract).
/// Só leitura: o Lumen não altera a agenda da pessoa.
class DeviceCalendarEvent {
  const DeviceCalendarEvent({
    required this.id,
    required this.title,
    required this.start,
    required this.end,
    this.allDay = false,
    this.calendarName = '',
  });

  final String id;
  final String title;
  final DateTime start;
  final DateTime end;
  final bool allDay;
  final String calendarName;

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'startMs': start.millisecondsSinceEpoch,
    'endMs': end.millisecondsSinceEpoch,
    'allDay': allDay,
    'calendar': calendarName,
  };

  static DeviceCalendarEvent? fromMap(Map<dynamic, dynamic> map) {
    final startMs = map['startMs'];
    final endMs = map['endMs'];
    if (startMs is! num || endMs is! num) return null;
    return DeviceCalendarEvent(
      id: '${map['id'] ?? ''}',
      title: '${map['title'] ?? ''}'.trim(),
      start: DateTime.fromMillisecondsSinceEpoch(startMs.toInt()),
      end: DateTime.fromMillisecondsSinceEpoch(endMs.toInt()),
      allDay: map['allDay'] == true,
      calendarName: '${map['calendar'] ?? ''}',
    );
  }
}
