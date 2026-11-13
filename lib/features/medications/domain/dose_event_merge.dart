import 'medication_log.dart';

/// Dose marcada no app Saúde, já sem tipos da plataforma.
class HealthDoseRecord {
  const HealthDoseRecord({
    required this.status,
    required this.loggedAt,
    this.scheduledAt,
  });

  /// `taken`, `skipped` ou `snoozed`; só os dois primeiros entram no Lumen.
  final String status;
  final DateTime loggedAt;

  /// Horário agendado no app Saúde; dose avulsa vem sem ele.
  final DateTime? scheduledAt;

  bool get isTaken => status == 'taken';
  bool get isSkipped => status == 'skipped';
}

/// O que o merge muda: logs novos vindos do Saúde e logs que receberam o
/// status do Saúde.
class HealthDoseMerge {
  const HealthDoseMerge({required this.added, required this.updated});

  final List<MedicationLog> added;
  final List<MedicationLog> updated;

  bool get isEmpty => added.isEmpty && updated.isEmpty;
}

/// Encaixa as doses do app Saúde nos logs de um remédio.
///
/// O horário da dose é o agendado no Saúde, ou o do registro na dose avulsa.
/// Dose que a pessoa marcou no Lumen (tomada ou pulada) não muda. Dose local
/// pendente ou adiada recebe o status do Saúde. Sem log no horário, entra um
/// log novo com id fixo, para a próxima leitura não duplicar.
HealthDoseMerge mergeHealthDoses({
  required String medicationId,
  required String medicationName,
  required List<MedicationLog> existing,
  required List<HealthDoseRecord> events,
}) {
  final bySlot = <String, MedicationLog>{
    for (final log in existing)
      if (log.medicationId == medicationId) _minuteKey(log.scheduledTime): log,
  };
  final added = <String, MedicationLog>{};
  final updated = <String, MedicationLog>{};

  final ordered = [...events]..sort((a, b) => a.loggedAt.compareTo(b.loggedAt));
  for (final event in ordered) {
    if (!event.isTaken && !event.isSkipped) continue;
    final slot = event.scheduledAt ?? event.loggedAt;
    final key = _minuteKey(slot);
    final current = bySlot[key];

    if (current == null) {
      final log = _fromHealth(
        id: 'apple_${_minuteStart(slot).millisecondsSinceEpoch}_$medicationId',
        medicationId: medicationId,
        medicationName: medicationName,
        scheduledTime: slot,
        event: event,
      );
      added[log.id] = log;
      bySlot[key] = log;
      continue;
    }

    final markedInLumen =
        current.source == MedicationLogSource.lumen &&
        (current.isTaken || current.skipped);
    if (markedInLumen) continue;
    final sameStatus =
        current.source == MedicationLogSource.appleHealth &&
        current.isTaken == event.isTaken &&
        current.skipped == event.isSkipped;
    if (sameStatus) continue;

    final next = _fromHealth(
      id: current.id,
      medicationId: medicationId,
      medicationName: current.medicationName,
      scheduledTime: current.scheduledTime,
      event: event,
    );
    if (added.containsKey(next.id)) {
      added[next.id] = next;
    } else {
      updated[next.id] = next;
    }
    bySlot[key] = next;
  }

  return HealthDoseMerge(
    added: added.values.toList(),
    updated: updated.values.toList(),
  );
}

MedicationLog _fromHealth({
  required String id,
  required String medicationId,
  required String medicationName,
  required DateTime scheduledTime,
  required HealthDoseRecord event,
}) {
  return MedicationLog(
    id: id,
    medicationId: medicationId,
    medicationName: medicationName,
    scheduledTime: scheduledTime,
    takenAt: event.isTaken ? event.loggedAt : null,
    skipped: event.isSkipped,
    source: MedicationLogSource.appleHealth,
  );
}

DateTime _minuteStart(DateTime time) =>
    DateTime(time.year, time.month, time.day, time.hour, time.minute);

String _minuteKey(DateTime time) {
  final minute = _minuteStart(time);
  return '${minute.year}-${minute.month}-${minute.day}-${minute.hour}-${minute.minute}';
}
