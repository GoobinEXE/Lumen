import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/time/lumen_day.dart';
import 'package:noa/features/medications/domain/medication_log.dart';
import 'package:noa/features/routine_mood/domain/mood_entry.dart';
import 'package:noa/features/therapist_export/domain/export_adherence.dart';
import 'package:noa/features/therapist_export/domain/period_detail.dart';
import 'package:noa/features/therapist_export/domain/period_export_stats.dart';
import 'package:noa/integrations/health/models/sleep_record.dart';

void main() {
  final today = DateTime(2026, 12, 28);

  MoodEntry entry(
    DateTime at, {
    FocusState focus = FocusState.focused,
    bool sensory = false,
    bool med = false,
    int valence = 3,
    DateTime? day,
    bool closing = false,
  }) => MoodEntry(
    id: at.toIso8601String(),
    timestamp: at,
    valence: valence,
    energy: EnergyLevel.low,
    focus: focus,
    sensoryOverload: sensory,
    tookMedication: med,
    assignedDay: day,
    isDayClosing: closing,
  );

  group('eixo de dias', () {
    test('tem o número de dias do período e termina hoje', () {
      final days = periodAxisDays(today: today, periodDays: 7);
      expect(days, hasLength(7));
      expect(days.first, DateTime(2026, 12, 22));
      expect(days.last, today);
    });

    test('cresce até o registro mais antigo, sem perder nenhum', () {
      final days = periodAxisDays(
        today: today,
        periodDays: 7,
        dataDays: [DateTime(2026, 12, 21, 23, 50)],
      );
      expect(days, hasLength(8));
      expect(days.first, DateTime(2026, 12, 21));
    });
  });

  test('madrugada conta no dia do Lumen e o fechamento vale o dia todo', () {
    final lateNight = entry(
      DateTime(2026, 12, 28, 1, 30),
      day: DateTime(2026, 12, 27),
    );
    // Virou a noite: 6h30 ainda é do dia anterior.
    final allNight = entry(
      DateTime(2026, 12, 28, 6, 30),
      day: DateTime(2026, 12, 27),
    );
    final closing = entry(
      DateTime(2026, 12, 28, 9),
      day: DateTime(2026, 12, 27),
      closing: true,
    );
    expect(dayPartOf(lateNight), DayPart.lateNight);
    expect(dayPartOf(allNight), DayPart.lateNight);
    expect(dayPartOf(closing), DayPart.wholeDay);
    expect(dayPartOf(entry(DateTime(2026, 12, 28, 6, 30))), DayPart.morning);
    expect(dayPartOf(entry(DateTime(2026, 12, 28, 12))), DayPart.afternoon);
    expect(dayPartOf(entry(DateTime(2026, 12, 28, 18))), DayPart.evening);

    final byDay = momentsByDay(
      days: periodAxisDays(today: today, periodDays: 7),
      entries: [lateNight, allNight, closing],
      matches: (_) => true,
    );
    expect(byDay.last.checkIns, 0);
    expect(byDay[5].byPart, {DayPart.lateNight: 2, DayPart.wholeDay: 1});
  });

  test('a soma por dia é igual à contagem do bloco em todos os tipos', () {
    final entries = [
      for (var i = 0; i < 20; i++)
        entry(
          DateTime(2026, 12, 28 - i % 7, 1 + i),
          focus: FocusState.values[i % 4],
          sensory: i % 3 == 0,
          med: i % 5 == 0,
          valence: 1 + i % 5,
          day: i == 0 ? DateTime(2026, 12, 27) : null,
        ),
    ];
    final stats = PeriodExportStats.from(
      sleepRecords: const [],
      moodEntries: entries,
    );
    final days = periodAxisDays(
      today: today,
      periodDays: 7,
      dataDays: entries.map((e) => e.day),
    );
    int total(MomentKind kind) => momentsByDay(
      days: days,
      entries: entries,
      matches: kind.matches,
    ).fold(0, (sum, d) => sum + d.count);

    expect(total(MomentKind.paralyzed), stats.paralyzedCount);
    expect(total(MomentKind.focused), stats.focusedCount);
    expect(total(MomentKind.sensory), stats.sensoryCount);
    expect(total(MomentKind.medication), stats.medCount);
    expect(
      valenceDistribution(entries).values.reduce((a, b) => a + b),
      entries.length,
    );
    expect(valenceDistribution(entries).keys, [5, 4, 3, 2, 1]);
    expect(energyDistribution(entries)[EnergyLevel.low], entries.length);
    expect(energyDistribution(entries)[EnergyLevel.hyper], 0);
  });

  test('estágios somam o total dormido e o resto fica sem estágio', () {
    SleepRecord night(int total, {int deep = 0, int rem = 0, int light = 0}) =>
        SleepRecord(
          date: today,
          bedtime: today,
          wakeTime: today.add(Duration(minutes: total)),
          totalSleep: Duration(minutes: total),
          deepSleep: Duration(minutes: deep),
          remSleep: Duration(minutes: rem),
          lightSleep: Duration(minutes: light),
        );
    final partial = SleepStageHours.of(night(420, deep: 60, rem: 60));
    expect(partial.unstaged, 5);
    final over = SleepStageHours.of(night(300, deep: 60, rem: 120, light: 240));
    expect(over.deep + over.rem + over.light, 5);
    expect(over.unstaged, 0);

    // Duas noites no mesmo dia: a barra é da mais longa.
    expect(
      sleepByDay([night(400), night(90)])[today]!.totalSleep.inMinutes,
      400,
    );
  });

  group('doses', () {
    MedicationLog log(
      DateTime at, {
      DateTime? taken,
      bool skipped = false,
      String med = 'a',
    }) => MedicationLog(
      id: '$med-$at-$taken',
      medicationId: med,
      medicationName: 'Remédio $med',
      scheduledTime: at,
      takenAt: taken,
      skipped: skipped,
    );
    final now = DateTime(2026, 12, 28, 20);
    final logs = [
      log(DateTime(2026, 12, 28, 8), taken: DateTime(2026, 12, 28, 8, 20)),
      log(DateTime(2026, 12, 27, 8), skipped: true),
      log(DateTime(2026, 12, 26, 8)),
      // 00:30 do dia 28 ainda é a noite do dia 27.
      log(DateTime(2026, 12, 28, 0, 30), taken: DateTime(2026, 12, 28, 0, 40)),
      log(DateTime(2026, 12, 28, 22)),
      log(DateTime(2026, 12, 10, 8)),
      log(DateTime(2026, 12, 28, 9), med: 'b'),
    ];

    test('a grade tem as mesmas doses da contagem do export', () {
      final adherence = doseAdherenceForPeriod(
        logs: logs,
        now: now,
        periodDays: 7,
      );
      final meds = dosesByMedication(
        adherence: adherence,
        logs: doseLogsInPeriod(logs: logs, now: now, periodDays: 7),
        clock: const LumenDayClock(),
      );
      expect(meds.map((m) => m.adherence.medicationId), ['a', 'b']);
      for (final med in meds) {
        final cells = [for (final s in med.slots) ...s.byDay.values];
        int of(DoseStatus s) => cells.where((c) => c == s).length;
        expect(of(DoseStatus.taken), med.adherence.taken);
        expect(of(DoseStatus.skipped), med.adherence.skipped);
        expect(of(DoseStatus.unmarked), med.adherence.unmarked);
        expect(med.logs, hasLength(med.adherence.total));
      }
    });

    test('dose de madrugada fica no dia anterior, depois das outras', () {
      final med = dosesByMedication(
        adherence: doseAdherenceForPeriod(logs: logs, now: now, periodDays: 7),
        logs: doseLogsInPeriod(logs: logs, now: now, periodDays: 7),
        clock: const LumenDayClock(),
      ).first;
      expect(med.slots.map((s) => s.minutes), [8 * 60, 30]);
      expect(med.slots.last.byDay.keys, [DateTime(2026, 12, 27)]);
    });
  });
}
