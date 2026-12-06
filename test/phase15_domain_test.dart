import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/calendar/domain/day_digest.dart';
import 'package:noa/features/calendar/domain/day_timeline.dart';
import 'package:noa/features/calendar/domain/device_calendar_event.dart';
import 'package:noa/features/cycle/domain/cycle.dart';
import 'package:noa/features/energy_curve/domain/energy_curve.dart';
import 'package:noa/features/exit_checklist/domain/exit_checklist.dart';
import 'package:noa/features/hyperfocus_expenses/domain/hyperfocus_expense.dart';
import 'package:noa/features/medications/domain/medication_log.dart';
import 'package:noa/features/mental_battery/domain/mental_battery.dart';
import 'package:noa/features/routine_mood/domain/mood_entry.dart';
import 'package:noa/features/routine_mood/domain/routine_snapshot.dart';
import 'package:noa/features/tasks/domain/task_completion.dart';
import 'package:noa/features/tasks/domain/task_item.dart';
import 'package:noa/features/therapist_export/domain/atypical_days.dart';
import 'package:noa/features/unstuck_assistant/domain/inertia.dart';
import 'package:noa/features/unstuck_assistant/domain/unstuck_session.dart';
import 'package:noa/integrations/health/models/heart_rate_sample.dart';

MoodEntry mood(
  DateTime at, {
  int valence = 3,
  FocusState focus = FocusState.focused,
  EnergyLevel energy = EnergyLevel.balanced,
  bool overload = false,
}) => MoodEntry(
  id: 'm${at.millisecondsSinceEpoch}',
  timestamp: at,
  valence: valence,
  energy: energy,
  focus: focus,
  sensoryOverload: overload,
);

void main() {
  final day = DateTime(2026, 11, 20);

  group('linha do dia (CAL03)', () {
    test('ordena por hora e tira o evento que o próprio Lumen criou', () {
      final digest = DayDigest(
        day: day,
        checkIns: [mood(DateTime(2026, 11, 20, 9), valence: 4)],
        snapshots: [
          RoutineSnapshot(
            id: 's1',
            savedAt: DateTime(2026, 11, 20, 9),
            calendarEventId: 'own',
          ),
        ],
        medicationLogs: [
          MedicationLog(
            id: 'l1',
            medicationId: 'med',
            medicationName: 'Venvanse',
            scheduledTime: DateTime(2026, 11, 20, 7),
            takenAt: DateTime(2026, 11, 20, 7, 10),
          ),
          MedicationLog(
            id: 'l2',
            medicationId: 'med',
            medicationName: 'Venvanse',
            scheduledTime: DateTime(2026, 11, 20, 13),
          ),
        ],
        completedTaskTitles: const [],
      );
      final events = buildDayTimeline(
        digest: digest,
        wakeTime: DateTime(2026, 11, 20, 6, 30),
        deviceEvents: [
          DeviceCalendarEvent(
            id: 'own',
            title: 'Rotina',
            start: DateTime(2026, 11, 20, 9),
            end: DateTime(2026, 11, 20, 9, 30),
          ),
          DeviceCalendarEvent(
            id: 'meet',
            title: 'Reunião',
            start: DateTime(2026, 11, 20, 14),
            end: DateTime(2026, 11, 20, 15),
          ),
          DeviceCalendarEvent(
            id: 'holiday',
            title: 'Feriado',
            start: DateTime(2026, 11, 20),
            end: DateTime(2026, 11, 21),
            allDay: true,
          ),
        ],
        unstuckSessions: [
          UnstuckSession(id: 'u', startedAt: DateTime(2026, 11, 20, 16)),
        ],
        expenses: [
          HyperfocusExpense(
            id: 'e',
            createdAt: DateTime(2026, 11, 20, 21),
            estimatedCost: 90,
          ),
        ],
      );

      expect(events.map((e) => e.eventType).toList(), [
        TimelineEventType.sleepWake,
        TimelineEventType.medicationDose,
        TimelineEventType.moodCheckin,
        TimelineEventType.calendarEvent,
        TimelineEventType.unstuckTriggered,
        TimelineEventType.impulseExpense,
      ]);
      expect(events[3].title, 'Reunião');
      expect(
        allDayEventsOn([
          DeviceCalendarEvent(
            id: 'holiday',
            title: 'Feriado',
            start: DateTime(2026, 11, 20),
            end: DateTime(2026, 11, 21),
            allDay: true,
          ),
        ], day).single.title,
        'Feriado',
      );
    });

    test('evento do aparelho lido do canal sem hora vira nulo', () {
      expect(DeviceCalendarEvent.fromMap({'id': 'x', 'title': 'a'}), isNull);
      final e = DeviceCalendarEvent.fromMap({
        'id': 7,
        'title': ' Dentista ',
        'startMs': DateTime(2026, 11, 20, 10).millisecondsSinceEpoch,
        'endMs': DateTime(2026, 11, 20, 11).millisecondsSinceEpoch,
      })!;
      expect(e.id, '7');
      expect(e.title, 'Dentista');
    });
  });

  group('gasto de hiperfoco (EXP01)', () {
    test('lê vírgula, ponto e milhar', () {
      expect(parseExpenseAmount('49,90'), 49.90);
      expect(parseExpenseAmount('49.90'), 49.90);
      expect(parseExpenseAmount('1.299,00'), 1299.0);
      expect(parseExpenseAmount('1,299.00'), 1299.0);
      expect(parseExpenseAmount('R\$ 30'), 30.0);
      expect(parseExpenseAmount(''), isNull);
      expect(parseExpenseAmount('0'), isNull);
    });

    test('soma só o mês e sobrevive ao toMap', () {
      final all = [
        HyperfocusExpense(
          id: 'a',
          createdAt: DateTime(2026, 11, 2),
          estimatedCost: 100,
          title: 'Tintas',
        ),
        HyperfocusExpense(
          id: 'b',
          createdAt: DateTime(2026, 10, 30),
          estimatedCost: 50,
        ),
      ];
      expect(expensesTotalForMonth(all, DateTime(2026, 11, 20)), 100);
      final back = HyperfocusExpense.fromMap(all.first.toMap())!;
      expect(back.title, 'Tintas');
      expect(back.status, ExpenseStatus.purchased);
    });
  });

  group('checklist de saída (VIS02)', () {
    test('marca, desmarca e zera no dia seguinte', () {
      var state = ExitChecklistState(day: day);
      state = state.toggle(ExitItem.keys).toggle(ExitItem.wallet);
      state = state.toggle(ExitItem.keys);
      expect(state.checked, {ExitItem.wallet});
      final back = ExitChecklistState.fromMap(state.toMap())!;
      expect(back.checked, {ExitItem.wallet});
      expect(back.forDay(DateTime(2026, 11, 20, 23)).checked, {
        ExitItem.wallet,
      });
      expect(back.forDay(DateTime(2026, 11, 21, 7)).checked, isEmpty);
    });
  });

  group('ciclo (J1)', () {
    final starts = [
      DateTime(2026, 9, 1),
      DateTime(2026, 9, 29),
      DateTime(2026, 10, 27),
    ];

    test('média dos ciclos completos e fase estimada', () {
      expect(averageCycleLength(starts), 28);
      expect(
        cycleReadingOn(starts, DateTime(2026, 10, 29))!.phase,
        CyclePhase.menstrual,
      );
      expect(
        cycleReadingOn(starts, DateTime(2026, 11, 3))!.phase,
        CyclePhase.follicular,
      );
      expect(
        cycleReadingOn(starts, DateTime(2026, 11, 10))!.phase,
        CyclePhase.ovulatory,
      );
      expect(
        cycleReadingOn(starts, DateTime(2026, 11, 15))!.phase,
        CyclePhase.luteal,
      );
      final late = cycleReadingOn(starts, DateTime(2026, 11, 21))!;
      expect(late.phase, CyclePhase.lateLuteal);
      expect(late.cycleDay, 26);
    });

    test(
      'sem início antes do dia, ou com o último há mais de 60 dias, não lê',
      () {
        expect(cycleReadingOn(starts, DateTime(2026, 8, 1)), isNull);
        expect(cycleReadingOn(starts, DateTime(2027, 1, 30)), isNull);
        expect(averageCycleLength([DateTime(2026, 1, 1)]), 28);
      },
    );

    test('separa foco baixo da lútea tardia e do resto', () {
      final split = cycleFocusSplit(starts, [
        for (var d = 21; d <= 23; d++)
          mood(DateTime(2026, 11, d, 10), focus: FocusState.scattered),
        for (var d = 2; d <= 4; d++) mood(DateTime(2026, 11, d, 10)),
      ]);
      expect(split.lateLutealCheckIns, 3);
      expect(split.lateLutealLowFocus, 3);
      expect(split.otherCheckIns, 3);
      expect(split.otherLowFocus, 0);
      expect(split.hasEnoughData, isTrue);
    });
  });

  group('curva de energia (VIS01)', () {
    test('usa só os check-ins do dia e corta as faixas na meia-noite', () {
      final curve = buildDayEnergyCurve(
        day: day,
        checkIns: [
          mood(DateTime(2026, 11, 19, 22)),
          mood(
            DateTime(2026, 11, 20, 15),
            energy: EnergyLevel.low,
            focus: FocusState.paralyzed,
          ),
          mood(DateTime(2026, 11, 20, 9, 30), energy: EnergyLevel.energized),
        ],
        sleep: [(DateTime(2026, 11, 19, 23), DateTime(2026, 11, 20, 6, 30))],
        doseWindows: [(DateTime(2026, 11, 20, 7), DateTime(2026, 11, 20, 17))],
      );
      expect(curve.energy.map((p) => p.hour), [9.5, 15]);
      expect(curve.energy.map((p) => p.level), [4, 2]);
      expect(curve.focus.last.level, 1);
      expect(curve.sleepBands.single.startHour, 0);
      expect(curve.sleepBands.single.endHour, 6.5);
      expect(curve.medicationBands.single.endHour, 17);
    });
  });

  group('bateria mental (J4)', () {
    test('cada sinal contra o próprio limiar, sem nota única', () {
      const reading = MentalBatteryReading(
        remMinutes: 60,
        hrvMs: 52,
        hrvIsRmssd: false,
      );
      expect(reading.rem, BatterySignal.low);
      expect(reading.hrv, BatterySignal.ok);
      const empty = MentalBatteryReading(
        remMinutes: null,
        hrvMs: null,
        hrvIsRmssd: true,
      );
      expect(empty.isEmpty, isTrue);
      expect(empty.hrv, BatterySignal.missing);
      expect(MentalBatteryReading.fraction(75, 75), 0.5);
    });
  });

  group('FC depois da dose (J3)', () {
    test('resume só a janela e marca pico 40 bpm acima do repouso', () {
      final start = DateTime(2026, 11, 20, 8);
      final samples = [
        HeartRateSample(
          at: start.subtract(const Duration(minutes: 5)),
          bpm: 140,
        ),
        HeartRateSample(at: start.add(const Duration(minutes: 30)), bpm: 80),
        HeartRateSample(at: start.add(const Duration(hours: 1)), bpm: 112),
      ];
      final summary = HeartRateSummary.of(
        samples,
        start,
        start.add(const Duration(hours: 4)),
      )!;
      expect(summary.maxBpm, 112);
      expect(summary.averageBpm, 96);
      expect(summary.isPeakOver(70), isTrue);
      expect(summary.isPeakOver(80), isFalse);
      expect(summary.isPeakOver(null), isFalse);
      expect(HeartRateSummary.of(const [], start, start), isNull);
    });
  });

  group('dias fora da curva (H4)', () {
    test(
      'junta humor baixo, travado, sobrecarga, Des-Trava repetido e gasto',
      () {
        final days = findAtypicalDays(
          start: DateTime(2026, 11, 14),
          end: DateTime(2026, 11, 21),
          checkIns: [
            mood(DateTime(2026, 11, 15, 9), valence: 2),
            mood(
              DateTime(2026, 11, 16, 9),
              focus: FocusState.paralyzed,
              overload: true,
            ),
            mood(DateTime(2026, 11, 17, 9), valence: 4),
            mood(DateTime(2026, 11, 1, 9), valence: 1),
          ],
          unstuck: [
            UnstuckSession(id: 'a', startedAt: DateTime(2026, 11, 18, 9)),
            UnstuckSession(id: 'b', startedAt: DateTime(2026, 11, 18, 15)),
            UnstuckSession(id: 'c', startedAt: DateTime(2026, 11, 19, 9)),
          ],
          expenses: [
            HyperfocusExpense(
              id: 'e',
              createdAt: DateTime(2026, 11, 20, 22),
              estimatedCost: 10,
            ),
          ],
        );
        expect(days.map((d) => d.day.day), [20, 18, 16, 15]);
        expect(days[2].reasons, {
          AtypicalReason.paralyzed,
          AtypicalReason.sensoryOverload,
        });
        expect(days[1].reasons, {AtypicalReason.repeatedUnstuck});
      },
    );
  });

  group('Des-Trava e inércia (F3, I6)', () {
    test('conta as aberturas dos últimos 7 dias', () {
      final now = DateTime(2026, 11, 20, 12);
      final sessions = [
        UnstuckSession(id: '1', startedAt: DateTime(2026, 11, 14, 9)),
        UnstuckSession(id: '2', startedAt: DateTime(2026, 11, 13, 23)),
        UnstuckSession(id: '3', startedAt: DateTime(2026, 11, 20, 8)),
      ];
      expect(unstuckUsesThisWeek(sessions, now), 2);
      final back = UnstuckSession.fromMap(
        sessions.first.copyWith(completed: true).toMap(),
      )!;
      expect(back.completed, isTrue);
    });

    test('aviso de inércia só depois das 14 h, abaixo de 2.000 passos', () {
      expect(
        showInertiaNudge(steps: 900, now: DateTime(2026, 11, 20, 15)),
        isTrue,
      );
      expect(
        showInertiaNudge(steps: 900, now: DateTime(2026, 11, 20, 10)),
        isFalse,
      );
      expect(
        showInertiaNudge(steps: 2500, now: DateTime(2026, 11, 20, 15)),
        isFalse,
      );
      expect(
        showInertiaNudge(steps: null, now: DateTime(2026, 11, 20, 15)),
        isFalse,
      );
    });
  });

  group('tarefas (TSK05, TSK06)', () {
    test('micro-passos limpam vazio, cortam em 3 e sobrevivem ao toMap', () {
      final task = TaskItem(
        id: 't',
        title: 'Lavar louça',
        microSteps: TaskItem.cleanMicroSteps([
          'Encher a pia',
          ' ',
          'Pratos',
          'Copos',
          'Panelas',
        ]),
      );
      expect(task.microSteps, ['Encher a pia', 'Pratos', 'Copos']);
      expect(TaskItem.fromMap(task.toMap()).microSteps, task.microSteps);
      expect(TaskItem.fromMap({'id': 'x', 'title': 'y'}).microSteps, isEmpty);
    });

    test('conta feitas por dia, hoje por último', () {
      final now = DateTime(2026, 11, 20, 18);
      final counts = completionsPerDay([
        TaskCompletion(taskId: 'a', title: 'a', at: DateTime(2026, 11, 20, 9)),
        TaskCompletion(taskId: 'b', title: 'b', at: DateTime(2026, 11, 20, 10)),
        TaskCompletion(taskId: 'a', title: 'a', at: DateTime(2026, 11, 14, 10)),
        TaskCompletion(taskId: 'a', title: 'a', at: DateTime(2026, 11, 13, 10)),
      ], now);
      expect(counts, [1, 0, 0, 0, 0, 0, 2]);
    });
  });

  group('cafeína e álcool no check-in (J2)', () {
    test('marcação volta do toMap e registro antigo vem vazio', () {
      final entry = MoodEntry(
        id: 'x',
        timestamp: day,
        valence: 3,
        energy: EnergyLevel.balanced,
        focus: FocusState.focused,
        intakeTags: const {IntakeTag.caffeine},
      );
      expect(MoodEntry.fromMap(entry.toMap()).intakeTags, {IntakeTag.caffeine});
      final old = entry.toMap()..remove('intakeTags');
      expect(MoodEntry.fromMap(old).intakeTags, isEmpty);
    });
  });
}
