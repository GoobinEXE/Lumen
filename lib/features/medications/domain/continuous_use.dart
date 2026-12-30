import 'medication_log.dart';

/// Leitura do uso regular de um remédio de efeito contínuo.
class ContinuousUse {
  const ContinuousUse({
    required this.daysTaken,
    required this.lastDays,
    required this.weekOfUse,
  });

  /// Para cada um dos últimos 7 dias (mais antigo primeiro), se houve dose
  /// tomada.
  final List<bool> lastDays;

  /// Quantos dos últimos 7 dias tiveram dose tomada.
  final int daysTaken;

  /// Semana de uso contada da primeira dose tomada registrada (1 = primeira
  /// semana), ou `null` sem dose registrada.
  final int? weekOfUse;
}

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

/// Constância dos últimos 7 dias (hoje incluído) e semana de uso de
/// [medicationId], só pelo que foi registrado em [logs].
ContinuousUse continuousUseOf({
  required String medicationId,
  required List<MedicationLog> logs,
  required DateTime now,
}) {
  final today = _day(now);
  final takenDays = <DateTime>{};
  DateTime? first;
  for (final log in logs) {
    if (log.medicationId != medicationId || log.takenAt == null) continue;
    final day = _day(log.takenAt!);
    takenDays.add(day);
    if (first == null || day.isBefore(first)) first = day;
  }
  final lastDays = [
    for (var back = 6; back >= 0; back--)
      takenDays.contains(DateTime(today.year, today.month, today.day - back)),
  ];
  int? week;
  if (first != null) {
    final days = DateTime.utc(
      today.year,
      today.month,
      today.day,
    ).difference(DateTime.utc(first.year, first.month, first.day)).inDays;
    week = days ~/ 7 + 1;
  }
  return ContinuousUse(
    daysTaken: lastDays.where((taken) => taken).length,
    lastDays: lastDays,
    weekOfUse: week,
  );
}
