import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/routine_mood/data/routine_repository.dart';
import 'package:noa/features/routine_mood/domain/daily_routine_state.dart';
import 'package:noa/features/routine_mood/domain/day_state.dart';
import 'package:noa/features/routine_mood/domain/routine_snapshot.dart';
import 'package:noa/features/state_of_mind/domain/state_of_mind_entry.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('água do dia civil sobrevive a save + reload', () {
    test(
      'reidratar os snapshots do dia restaura a água, não zera',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final repo = RoutineRepository(prefs);
        final day = DateTime(2026, 10, 2, 9);

        await repo.appendSnapshot(
          RoutineSnapshot(
            id: 'snap-1',
            savedAt: day,
            waterGlasses: 2,
            stateOfMind: StateOfMindEntry(timestamp: day, valence: 0.1),
          ),
        );

        // Simula reabrir o app: SharedPreferences é lido de novo e um novo
        // repositório é criado, como faria um novo `todayDayStateProvider`.
        final reloadedPrefs = await SharedPreferences.getInstance();
        final reloadedRepo = RoutineRepository(reloadedPrefs);
        final rehydratedWater = dayStateFrom(
          reloadedRepo.getSnapshotsForDate(day),
        ).waterGlasses;

        expect(rehydratedWater, 2);
        expect(rehydratedWater, isNot(0));
      },
    );

    test(
      'segundo snapshot do mesmo dia com água maior vence na reidratação',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final repo = RoutineRepository(prefs);
        final day = DateTime(2026, 10, 2, 9);
        final later = DateTime(2026, 10, 2, 18);

        // Cards de check-in (com SoM), sem registro do dia.
        await repo.appendSnapshot(
          RoutineSnapshot(
            id: 'snap-1',
            savedAt: day,
            waterGlasses: 2,
            stateOfMind: StateOfMindEntry(timestamp: day, valence: 0.1),
          ),
        );
        await repo.appendSnapshot(
          RoutineSnapshot(
            id: 'snap-2',
            savedAt: later,
            waterGlasses: 3,
            stateOfMind: StateOfMindEntry(timestamp: later, valence: 0.3),
          ),
        );

        final rehydratedWater = dayStateFrom(
          repo.getSnapshotsForDate(day),
        ).waterGlasses;

        expect(rehydratedWater, 3);
      },
    );

    test(
      'cleared state pós-save preserva waterGlasses via copyWith explícito',
      () {
        final beforeSave = DailyRoutineState(
          date: DateTime(2026, 10, 2),
          waterGlasses: 4,
          mainFocusAnchor: 'Terminar relatório',
          eveningReflection: 'Dia puxado',
        );

        // Mesmo padrão de `_saveRoutine`: limpa campos íntimos, mas
        // preserva a água do dia explicitamente.
        final cleared = DailyRoutineState(
          date: beforeSave.date,
          microHabits: beforeSave.microHabits,
          waterGlasses: beforeSave.waterGlasses,
        );

        expect(cleared.waterGlasses, 4);
        expect(cleared.mainFocusAnchor, isEmpty);
      },
    );

    test('dia sem snapshot nenhum reidrata com água zero (comportamento esperado)', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = RoutineRepository(prefs);
      final day = DateTime(2026, 10, 3, 9);

      final rehydratedWater = dayStateFrom(
        repo.getSnapshotsForDate(day),
      ).waterGlasses;

      expect(rehydratedWater, 0);
    });
  });
}
