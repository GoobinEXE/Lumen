import '../../../core/time/civil_day.dart';
import '../../../core/time/lumen_day.dart';
import '../../../integrations/health/models/daily_recovery_snapshot.dart';
import '../../../integrations/health/models/sleep_record.dart';
import '../../medications/domain/medication_log.dart';
import '../../routine_mood/domain/mood_entry.dart';
import 'export_adherence.dart';

/// Dias do eixo dos gráficos: os [periodDays] que terminam em [today]. O corte
/// do export é por hora, então um registro do começo do período pode cair num
/// dia antes; o eixo cresce até ele para a soma por dia bater com o bloco.
List<DateTime> periodAxisDays({
  required DateTime today,
  required int periodDays,
  Iterable<DateTime> dataDays = const [],
}) {
  var last = civilDay(today);
  var first = DateTime(last.year, last.month, last.day - (periodDays - 1));
  for (final raw in dataDays) {
    final day = civilDay(raw);
    if (day.isBefore(first)) first = day;
    if (day.isAfter(last)) last = day;
  }
  return [
    for (var i = 0; i <= civilDaysBetween(first, last); i++)
      DateTime(first.year, first.month, first.day + i),
  ];
}

/// O que um bloco de contagem do card conta entre os check-ins.
enum MomentKind {
  paralyzed,
  focused,
  sensory,
  medication;

  /// Mesma condição de `PeriodExportStats`.
  bool matches(MoodEntry entry) => switch (this) {
    MomentKind.paralyzed => entry.focus == FocusState.paralyzed,
    MomentKind.focused => entry.focus == FocusState.focused,
    MomentKind.sensory => entry.sensoryOverload,
    MomentKind.medication => entry.tookMedication,
  };
}

/// Parte do dia, na ordem em que a pessoa vive o dia.
enum DayPart { morning, afternoon, evening, lateNight, wholeDay }

/// O check-in de fechamento fala do dia inteiro, mesmo feito na manhã
/// seguinte. Um registro depois da meia-noite que ainda é do dia anterior
/// conta como madrugada, a qualquer hora.
DayPart dayPartOf(MoodEntry entry) {
  if (entry.isDayClosing) return DayPart.wholeDay;
  final hour = entry.timestamp.hour;
  if (hour < 5 || civilDay(entry.timestamp).isAfter(entry.day)) {
    return DayPart.lateNight;
  }
  if (hour < 12) return DayPart.morning;
  if (hour < 18) return DayPart.afternoon;
  return DayPart.evening;
}

/// Check-ins de um dia do Lumen e, entre eles, os do tipo pedido.
class DayMoments {
  const DayMoments({
    required this.day,
    required this.checkIns,
    required this.byPart,
  });

  final DateTime day;

  /// Todos os check-ins do dia; zero quer dizer dia sem leitura.
  final int checkIns;
  final Map<DayPart, int> byPart;

  int get count => byPart.values.fold(0, (sum, n) => sum + n);
}

/// Um item por dia de [days], na mesma ordem.
List<DayMoments> momentsByDay({
  required List<DateTime> days,
  required List<MoodEntry> entries,
  required bool Function(MoodEntry entry) matches,
}) {
  final byDay = _groupByDay(entries, (e) => e.day);
  return [
    for (final day in days)
      DayMoments(
        day: day,
        checkIns: byDay[day]?.length ?? 0,
        byPart: _countBy(
          (byDay[day] ?? const <MoodEntry>[]).where(matches),
          dayPartOf,
        ),
      ),
  ];
}

/// Quantos check-ins em cada nível de humor (1 a 5), inclusive os zerados.
Map<int, int> valenceDistribution(List<MoodEntry> entries) {
  final counts = _countBy(entries, (e) => e.valence.clamp(1, 5));
  return {for (var v = 5; v >= 1; v--) v: counts[v] ?? 0};
}

Map<EnergyLevel, int> energyDistribution(List<MoodEntry> entries) {
  final counts = _countBy(entries, (e) => e.energy);
  return {for (final e in EnergyLevel.values.reversed) e: counts[e] ?? 0};
}

/// Noite principal de cada dia (a mais longa, se houver mais de uma).
Map<DateTime, SleepRecord> sleepByDay(List<SleepRecord> records) {
  final result = <DateTime, SleepRecord>{};
  for (final record in records) {
    final day = civilDay(record.date);
    final current = result[day];
    if (current == null || record.totalSleep > current.totalSleep) {
      result[day] = record;
    }
  }
  return result;
}

/// Horas de cada estágio de uma noite. A soma é sempre o total dormido: o
/// que o aparelho não classificou fica em [unstaged].
class SleepStageHours {
  const SleepStageHours({
    required this.deep,
    required this.rem,
    required this.light,
    required this.unstaged,
  });

  factory SleepStageHours.of(SleepRecord record) {
    var left = record.totalSleep.inMinutes;
    double take(Duration stage) {
      final minutes = stage.inMinutes.clamp(0, left);
      left -= minutes;
      return minutes / 60;
    }

    return SleepStageHours(
      deep: take(record.deepSleep),
      rem: take(record.remSleep),
      light: take(record.lightSleep),
      unstaged: left / 60,
    );
  }

  final double deep;
  final double rem;
  final double light;
  final double unstaged;
}

/// Leitura de recuperação de cada dia.
Map<DateTime, DailyRecoverySnapshot> recoveryByDay(
  List<DailyRecoverySnapshot> snapshots,
) => {for (final s in snapshots) civilDay(s.date): s};

enum DoseStatus { taken, skipped, unmarked }

/// Mesma ordem de decisão de `doseAdherenceForPeriod`.
DoseStatus doseStatusOf(MedicationLog log) => log.isTaken
    ? DoseStatus.taken
    : log.skipped
    ? DoseStatus.skipped
    : DoseStatus.unmarked;

/// Dia de Remédios de uma dose: a madrugada antes do corte é do dia anterior.
DateTime doseDay(MedicationLog log, LumenDayClock clock) =>
    LumenDayClock(cutoffMinutes: clock.cutoffMinutes).dayOf(log.scheduledTime);

/// Linha da grade de um remédio: um horário marcado e o estado por dia.
class DoseSlotRow {
  const DoseSlotRow({required this.minutes, required this.byDay});

  /// Horário marcado em minutos depois da meia-noite.
  final int minutes;
  final Map<DateTime, DoseStatus> byDay;
}

/// Doses de um remédio no período, com a contagem do export.
class MedicationDoses {
  const MedicationDoses({
    required this.adherence,
    required this.logs,
    required this.slots,
  });

  final DoseAdherence adherence;

  /// Da mais recente para a mais antiga.
  final List<MedicationLog> logs;
  final List<DoseSlotRow> slots;
}

/// [logs] já recortados por [doseLogsInPeriod]; a ordem segue [adherence].
List<MedicationDoses> dosesByMedication({
  required List<DoseAdherence> adherence,
  required List<MedicationLog> logs,
  required LumenDayClock clock,
}) {
  final byMedication = <String, List<MedicationLog>>{};
  for (final log in logs) {
    byMedication.putIfAbsent(log.medicationId, () => []).add(log);
  }
  return [
    for (final dose in adherence)
      MedicationDoses(
        adherence: dose,
        logs: (byMedication[dose.medicationId] ?? [])
          ..sort((a, b) => b.scheduledTime.compareTo(a.scheduledTime)),
        slots: _slotsOf(byMedication[dose.medicationId] ?? const [], clock),
      ),
  ];
}

List<DoseSlotRow> _slotsOf(List<MedicationLog> logs, LumenDayClock clock) {
  final slots = <int, Map<DateTime, DoseStatus>>{};
  for (final log in logs) {
    final time = log.scheduledTime;
    final row = slots.putIfAbsent(time.hour * 60 + time.minute, () => {});
    final day = doseDay(log, clock);
    final status = doseStatusOf(log);
    final current = row[day];
    // Dois registros do mesmo horário: vale o que diz mais (tomada primeiro).
    if (current == null || status.index < current.index) row[day] = status;
  }
  // Em ordem do dia da pessoa: a dose das 00:30 vem depois da das 22:00.
  int order(int minutes) =>
      clock.isNightClock(minutes) ? minutes + 24 * 60 : minutes;
  final keys = slots.keys.toList()
    ..sort((a, b) => order(a).compareTo(order(b)));
  return [for (final k in keys) DoseSlotRow(minutes: k, byDay: slots[k]!)];
}

Map<DateTime, List<T>> _groupByDay<T>(
  Iterable<T> items,
  DateTime Function(T item) dayOf,
) {
  final result = <DateTime, List<T>>{};
  for (final item in items) {
    result.putIfAbsent(dayOf(item), () => []).add(item);
  }
  return result;
}

Map<K, int> _countBy<T, K>(Iterable<T> items, K Function(T item) keyOf) {
  final result = <K, int>{};
  for (final item in items) {
    final key = keyOf(item);
    result[key] = (result[key] ?? 0) + 1;
  }
  return result;
}
