import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/time/lumen_day.dart';
import 'package:noa/features/calendar/domain/day_digest.dart';
import 'package:noa/features/calendar/domain/day_timeline.dart';
import 'package:noa/features/energy_curve/domain/energy_curve.dart';
import 'package:noa/features/hyperfocus_expenses/domain/hyperfocus_expense.dart';
import 'package:noa/features/medications/data/medication_repository.dart';
import 'package:noa/features/medications/domain/medication.dart';
import 'package:noa/features/medications/domain/medication_log.dart';
import 'package:noa/features/routine_mood/domain/mood_entry.dart';
import 'package:noa/features/routine_mood/domain/routine_snapshot.dart';
import 'package:noa/features/tasks/domain/task_completion.dart';
import 'package:noa/features/therapist_export/domain/atypical_days.dart';
import 'package:noa/features/unstuck_assistant/domain/unstuck_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Registros feitos depois da meia-noite, antes de dormir, contam no dia que
/// a pessoa ainda estava vivendo (docs/DIA_E_SONO.md, etapa 2.4).
void main() {
  final lateNight = DateTime(2026, 12, 11, 1, 20);
  final personDay = DateTime(2026, 12, 10);

  group('dia gravado no registro', () {
    test('check-in guarda o dia e o fechamento', () {
      final entry = MoodEntry(
        id: 'm1',
        timestamp: lateNight,
        valence: 3,
        energy: EnergyLevel.low,
        focus: FocusState.scattered,
        assignedDay: personDay,
        isDayClosing: true,
      );
      final back = MoodEntry.fromMap(entry.toMap());

      expect(back.day, personDay);
      expect(back.isDayClosing, isTrue);
    });

    test('check-in antigo sem o campo usa o dia civil', () {
      final map = MoodEntry(
        id: 'm2',
        timestamp: lateNight,
        valence: 4,
        energy: EnergyLevel.balanced,
        focus: FocusState.focused,
      ).toMap()..remove('day');

      final back = MoodEntry.fromMap(map);

      expect(back.day, DateTime(2026, 12, 11));
      expect(back.isDayClosing, isFalse);
    });

    test('card do dia guarda o dia do Lumen', () {
      final snap = RoutineSnapshot(
        id: 's1',
        savedAt: lateNight,
        assignedDay: personDay,
      );

      expect(RoutineSnapshot.fromMap(snap.toMap()).day, personDay);
    });

    test('Des-Trava e gasto guardam o dia', () {
      final session = UnstuckSession(
        id: 'u1',
        startedAt: lateNight,
        assignedDay: personDay,
      );
      final expense = HyperfocusExpense(
        id: 'e1',
        createdAt: lateNight,
        estimatedCost: 50,
        assignedDay: personDay,
      );

      expect(UnstuckSession.fromMap(session.toMap())!.day, personDay);
      expect(
        UnstuckSession.fromMap(session.toMap())!.copyWith(completed: true).day,
        personDay,
      );
      expect(HyperfocusExpense.fromMap(expense.toMap())!.day, personDay);
    });

    test('tarefa concluída de madrugada conta no dia anterior', () {
      final done = TaskCompletion(
        taskId: 't1',
        title: 'Lavar a louça',
        at: lateNight,
        assignedDay: personDay,
      );

      final perDay = completionsPerDay([
        TaskCompletion.fromMap(done.toMap())!,
      ], personDay);

      expect(perDay.last, 1);
    });
  });

  group('somas pelo dia do Lumen', () {
    test('gasto de 1 de dezembro antes de dormir fica em novembro', () {
      final expense = HyperfocusExpense(
        id: 'e2',
        createdAt: DateTime(2026, 12, 1, 0, 40),
        estimatedCost: 120,
        assignedDay: DateTime(2026, 11, 30),
      );

      expect(expensesTotalForMonth([expense], DateTime(2026, 11, 15)), 120);
      expect(expensesTotalForMonth([expense], DateTime(2026, 12, 15)), 0);
    });

    test('Des-Trava da semana conta pelo dia gravado', () {
      final sessions = [
        UnstuckSession(id: 'a', startedAt: lateNight, assignedDay: personDay),
        UnstuckSession(id: 'b', startedAt: DateTime(2026, 12, 3, 10)),
        UnstuckSession(id: 'c', startedAt: DateTime(2026, 12, 4, 10)),
      ];

      // 4 a 10 de dezembro: a de 3 de dezembro fica de fora.
      expect(unstuckUsesThisWeek(sessions, personDay), 2);
    });

    test('dia fora da curva agrupa pelo dia do Lumen', () {
      final days = findAtypicalDays(
        start: DateTime(2026, 12, 4),
        end: DateTime(2026, 12, 12),
        checkIns: [
          MoodEntry(
            id: 'm3',
            timestamp: lateNight,
            valence: 1,
            energy: EnergyLevel.drained,
            focus: FocusState.paralyzed,
            assignedDay: personDay,
          ),
        ],
        unstuck: [
          UnstuckSession(id: 'u2', startedAt: DateTime(2026, 12, 10, 21)),
          UnstuckSession(
            id: 'u3',
            startedAt: lateNight,
            assignedDay: personDay,
          ),
        ],
      );

      expect(days, hasLength(1));
      expect(days.single.day, personDay);
      expect(days.single.reasons, {
        AtypicalReason.lowMood,
        AtypicalReason.paralyzed,
        AtypicalReason.repeatedUnstuck,
      });
    });
  });

  group('curva e linha do dia depois da meia-noite', () {
    test('check-in da 01:20 entra na curva do dia anterior, na hora 25', () {
      final curve = buildDayEnergyCurve(
        day: personDay,
        checkIns: [
          MoodEntry(
            id: 'm4',
            timestamp: lateNight,
            valence: 3,
            energy: EnergyLevel.low,
            focus: FocusState.scattered,
            assignedDay: personDay,
          ),
          MoodEntry(
            id: 'm5',
            timestamp: DateTime(2026, 12, 11, 1, 30),
            valence: 3,
            energy: EnergyLevel.low,
            focus: FocusState.scattered,
            assignedDay: personDay,
            isDayClosing: true,
          ),
        ],
      );

      expect(curve.energy, hasLength(1));
      expect(curve.energy.single.hour, closeTo(25.33, 0.01));
    });

    test('dose das 00:30 aparece na linha do dia anterior', () {
      final digest = DayDigest(
        day: personDay,
        checkIns: const [],
        snapshots: const [],
        medicationLogs: [
          MedicationLog(
            id: 'l1',
            medicationId: 'mel',
            medicationName: 'Melatonina',
            scheduledTime: DateTime(2026, 12, 11, 0, 30),
            takenAt: DateTime(2026, 12, 11, 0, 35),
          ),
        ],
        completedTaskTitles: const [],
      );

      final events = buildDayTimeline(digest: digest);

      expect(events.single.eventType, TimelineEventType.medicationDose);
    });
  });

  group('doses no dia da pessoa', () {
    late MedicationRepository repo;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      repo = MedicationRepository(await SharedPreferences.getInstance());
      await repo.saveMedication(
        const Medication(
          id: 'mel',
          name: 'Melatonina',
          dosage: '3mg',
          scheduledTimes: ['08:00', '00:30'],
        ),
      );
    });

    test('a dose das 00:30 é da noite do dia, não da madrugada dele', () async {
      final logs = await repo.getLogsForPersonDay(
        personDay,
        const LumenDayClock(),
      );

      expect(logs.map((l) => l.scheduledTime), [
        DateTime(2026, 12, 10, 8),
        DateTime(2026, 12, 11, 0, 30),
      ]);
    });

    test('a leitura sem gravar devolve o mesmo recorte', () async {
      await repo.getLogsForPersonDay(personDay, const LumenDayClock());

      final logs = await repo.getLogsForPersonDayReadOnly(
        personDay,
        const LumenDayClock(),
      );

      expect(logs, hasLength(2));
      expect(logs.last.scheduledTime, DateTime(2026, 12, 11, 0, 30));
    });
  });
}
