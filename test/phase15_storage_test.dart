import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/persistence/async_mutex.dart';
import 'package:noa/features/cycle/data/cycle_repository.dart';
import 'package:noa/features/hyperfocus_expenses/data/expense_repository.dart';
import 'package:noa/features/tasks/data/task_completion_log.dart';
import 'package:noa/features/tasks/data/task_repository.dart';
import 'package:noa/features/tasks/domain/task_item.dart';
import 'package:noa/features/unstuck_assistant/data/unstuck_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(PersistenceLocks.restartForTest);

  test(
    'gasto grava, lê e apaga; texto ilegível não vira lista vazia',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = ExpenseRepository(prefs);
      final after = await repo.add(amount: 42.5, at: DateTime(2026, 11, 20));
      expect(after.single.estimatedCost, 42.5);
      await repo.remove(after.single.id);
      expect(await repo.getAll(), isEmpty);

      SharedPreferences.setMockInitialValues({
        hyperfocusExpensesKey: '{quebrado',
      });
      final broken = await SharedPreferences.getInstance();
      await ExpenseRepository(
        broken,
      ).add(amount: 1, at: DateTime(2026, 11, 20));
      expect(broken.getString(hyperfocusExpensesKey), '{quebrado');
    },
  );

  test('Des-Trava guarda a abertura e marca quando chega ao fim', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = UnstuckRepository(prefs);
    final session = await repo.start(DateTime(2026, 11, 20, 9));
    await repo.markCompleted(session.id);
    expect(repo.readSync().single.completed, isTrue);
  });

  test('ciclo ordena, não repete o dia e apaga a data', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = CycleRepository(prefs);
    expect(repo.enabled, isFalse);
    await repo.addStart(DateTime(2026, 10, 27, 15));
    await repo.addStart(DateTime(2026, 9, 29));
    await repo.addStart(DateTime(2026, 10, 27));
    expect(repo.readStarts(), [DateTime(2026, 9, 29), DateTime(2026, 10, 27)]);
    await repo.removeStart(DateTime(2026, 9, 29));
    expect(repo.readStarts(), [DateTime(2026, 10, 27)]);
  });

  test(
    'concluir tarefa entra no histórico e desmarcar no mesmo dia tira',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = TaskRepository(prefs);
      await repo.saveAll([const TaskItem(id: 't', title: 'Regar')]);
      await repo.markComplete('t', DateTime.now());
      final log = TaskCompletionLog(prefs);
      expect(log.readSync().single.title, 'Regar');
      await repo.markIncomplete('t');
      expect(log.readSync(), isEmpty);
    },
  );
}
