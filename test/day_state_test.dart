import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/routine_mood/data/routine_repository.dart';
import 'package:noa/features/routine_mood/domain/day_state.dart';
import 'package:noa/features/routine_mood/domain/routine_snapshot.dart';
import 'package:noa/features/state_of_mind/domain/state_of_mind_entry.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final morning = DateTime(2026, 10, 2, 9);

  RoutineSnapshot checkInCard(String id, DateTime at, {int water = 0}) {
    return RoutineSnapshot(
      id: id,
      savedAt: at,
      waterGlasses: water,
      stateOfMind: StateOfMindEntry(timestamp: at, valence: 0.2),
    );
  }

  group('RoutineSnapshot.isDayState', () {
    test('card de check-in, nota, evento e legado não são registro do dia', () {
      expect(checkInCard('a', morning).isDayState, isFalse);
      expect(
        RoutineSnapshot(
          id: 'b',
          savedAt: morning,
          eveningReflection: 'Dia puxado',
        ).isDayState,
        isFalse,
      );
      expect(
        RoutineSnapshot(
          id: 'c',
          savedAt: morning,
          therapistNotes: 'Falar do sono',
        ).isDayState,
        isFalse,
      );
      expect(
        RoutineSnapshot(
          id: 'd',
          savedAt: morning,
          calendarEventId: 'evt',
        ).isDayState,
        isFalse,
      );
      expect(
        RoutineSnapshot(
          id: 'legacy_${morning.millisecondsSinceEpoch}',
          savedAt: morning,
          waterGlasses: 3,
        ).isDayState,
        isFalse,
      );
    });

    test('só água e Foco é registro do dia', () {
      expect(
        RoutineSnapshot(
          id: 'e',
          savedAt: morning,
          waterGlasses: 2,
          mainFocusAnchor: 'Enviar proposta',
        ).isDayState,
        isTrue,
      );
    });
  });

  group('dayStateFrom', () {
    test('dia vazio começa com zero copos e sem Foco', () {
      expect(dayStateFrom(const []), (waterGlasses: 0, mainFocusAnchor: ''));
    });

    test('sem registro do dia, vale o maior total e o Foco do último card', () {
      final cards = [
        checkInCard('a', morning, water: 3),
        RoutineSnapshot(
          id: 'b',
          savedAt: morning.add(const Duration(hours: 4)),
          waterGlasses: 2,
          mainFocusAnchor: 'Enviar proposta',
          eveningReflection: 'Rendeu',
        ),
      ];

      expect(dayStateFrom(cards), (
        waterGlasses: 3,
        mainFocusAnchor: 'Enviar proposta',
      ));
    });

    test('com registro do dia, vale o dele, mesmo com card maior', () {
      final snapshots = [
        checkInCard('a', morning, water: 4),
        RoutineSnapshot(id: 'dia', savedAt: morning, waterGlasses: 1),
      ];

      expect(dayStateFrom(snapshots).waterGlasses, 1);
      expect(routineCards(snapshots).map((s) => s.id), ['a']);
    });
  });

  group('RoutineRepository.mergeTodayDayState', () {
    late RoutineRepository repo;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      repo = RoutineRepository(await SharedPreferences.getInstance());
    });

    test('toques somam no mesmo registro, sem criar card', () async {
      final first = await repo.mergeTodayDayState(now: morning, waterDelta: 1);
      final second = await repo.mergeTodayDayState(
        now: morning.add(const Duration(hours: 1)),
        waterDelta: 1,
      );

      final snapshots = repo.getSnapshotsForDate(morning);
      expect(snapshots, hasLength(1));
      expect(second.id, first.id);
      expect(snapshots.single.waterGlasses, 2);
      expect(routineCards(snapshots), isEmpty);
    });

    test('tirar copo não passa de zero', () async {
      await repo.mergeTodayDayState(now: morning, waterDelta: 1);
      await repo.mergeTodayDayState(now: morning, waterDelta: -1);
      await repo.mergeTodayDayState(now: morning, waterDelta: -1);

      expect(dayStateFrom(repo.getSnapshotsForDate(morning)).waterGlasses, 0);
    });

    test('herda água e Foco do último card e não mexe nos cards', () async {
      await repo.appendSnapshot(
        RoutineSnapshot(
          id: 'card',
          savedAt: morning,
          waterGlasses: 3,
          mainFocusAnchor: 'Enviar proposta',
          stateOfMind: StateOfMindEntry(timestamp: morning, valence: 0.2),
        ),
      );

      await repo.mergeTodayDayState(
        now: morning.add(const Duration(hours: 2)),
        waterDelta: 1,
      );

      final snapshots = repo.getSnapshotsForDate(morning);
      final card = snapshots.firstWhere((s) => s.id == 'card');
      expect(card.waterGlasses, 3);
      expect(dayStateFrom(snapshots), (
        waterGlasses: 4,
        mainFocusAnchor: 'Enviar proposta',
      ));
    });

    test('trocar e soltar o Foco do dia', () async {
      await repo.mergeTodayDayState(
        now: morning,
        mainFocusAnchor: 'Enviar proposta',
      );
      expect(
        dayStateFrom(repo.getSnapshotsForDate(morning)).mainFocusAnchor,
        'Enviar proposta',
      );

      await repo.mergeTodayDayState(now: morning, mainFocusAnchor: '');
      expect(
        dayStateFrom(repo.getSnapshotsForDate(morning)).mainFocusAnchor,
        isEmpty,
      );
    });

    test('dia só com água não aparece marcado no calendário', () async {
      await repo.mergeTodayDayState(now: morning, waterDelta: 2);

      final reopened = RoutineRepository(await SharedPreferences.getInstance());
      expect(reopened.markedDays(), isEmpty);
      expect(
        dayStateFrom(reopened.getSnapshotsForDate(morning)).waterGlasses,
        2,
      );
    });
  });

  group('resolveDayFocus', () {
    test('Foco só vai para o card se ainda for uma tarefa de hoje', () {
      expect(
        resolveDayFocus('Enviar proposta', ['Ler', 'Enviar proposta']),
        'Enviar proposta',
      );
      expect(resolveDayFocus('Enviar proposta', ['Enviar a proposta']), '');
      expect(resolveDayFocus('', ['Ler']), '');
    });
  });
}
