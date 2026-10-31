import '../../medications/domain/medication_log.dart';

/// Doses de um remédio no período do export, contadas só pelo que foi
/// registrado em [MedicationLog].
class DoseAdherence {
  const DoseAdherence({
    required this.medicationId,
    required this.medicationName,
    required this.taken,
    required this.skipped,
    required this.unmarked,
  });

  final String medicationId;
  final String medicationName;
  final int taken;
  final int skipped;

  /// Dose com horário vencido sem tomada nem pulo (inclui adiada que passou).
  final int unmarked;

  int get total => taken + skipped + unmarked;
}

extension DoseAdherenceTotals on List<DoseAdherence> {
  int get totalTaken => fold(0, (sum, dose) => sum + dose.taken);
  int get totalDoses => fold(0, (sum, dose) => sum + dose.total);
}

/// Agrupa os logs dos últimos [periodDays] por remédio, em ordem de nome.
///
/// Dose com horário depois de [now] não conta. Dia sem log não vira dose
/// perdida: o export descreve só o que o app registrou. O nome vem do log
/// mais recente, para um remédio renomeado aparecer uma vez só.
List<DoseAdherence> doseAdherenceForPeriod({
  required List<MedicationLog> logs,
  required DateTime now,
  required int periodDays,
}) {
  final start = now.subtract(Duration(days: periodDays));
  final byMedication = <String, _DoseCounter>{};
  for (final log in logs) {
    final scheduled = log.scheduledTime;
    if (scheduled.isBefore(start) || scheduled.isAfter(now)) continue;
    final counter = byMedication.putIfAbsent(
      log.medicationId,
      () => _DoseCounter(log.medicationName, scheduled),
    );
    if (scheduled.isAfter(counter.latest)) {
      counter
        ..name = log.medicationName
        ..latest = scheduled;
    }
    if (log.isTaken) {
      counter.taken++;
    } else if (log.skipped) {
      counter.skipped++;
    } else {
      counter.unmarked++;
    }
  }

  final result = [
    for (final entry in byMedication.entries)
      DoseAdherence(
        medicationId: entry.key,
        medicationName: entry.value.name,
        taken: entry.value.taken,
        skipped: entry.value.skipped,
        unmarked: entry.value.unmarked,
      ),
  ];
  result.sort(
    (a, b) => a.medicationName.toLowerCase().compareTo(
      b.medicationName.toLowerCase(),
    ),
  );
  return result;
}

class _DoseCounter {
  _DoseCounter(this.name, this.latest);

  String name;
  DateTime latest;
  int taken = 0;
  int skipped = 0;
  int unmarked = 0;
}
