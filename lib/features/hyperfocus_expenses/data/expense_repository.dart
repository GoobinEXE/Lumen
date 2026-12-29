import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../core/persistence/local_list_store.dart';
import '../domain/hyperfocus_expense.dart';

const hyperfocusExpensesKey = 'noa_hyperfocus_expenses_v1';

class ExpenseRepository {
  ExpenseRepository(SharedPreferences prefs)
    : _store = LocalListStore<HyperfocusExpense>(
        prefs: prefs,
        key: hyperfocusExpensesKey,
        fromMap: HyperfocusExpense.fromMap,
        toMap: (e) => e.toMap(),
      );

  final LocalListStore<HyperfocusExpense> _store;
  static const _uuid = Uuid();

  Future<List<HyperfocusExpense>> getAll() => _store.read();

  /// Grava um gasto anotado em [at]. [day] é o dia da compra e [purchasedAt]
  /// a hora dela; [timeUnknown] marca a compra sem hora.
  Future<List<HyperfocusExpense>> add({
    required double amount,
    required DateTime at,
    DateTime? day,
    DateTime? purchasedAt,
    bool timeUnknown = false,
    String title = '',
  }) {
    final expense = HyperfocusExpense(
      id: _uuid.v4(),
      createdAt: at,
      assignedDay: day,
      purchasedAt: purchasedAt,
      timeUnknown: timeUnknown,
      estimatedCost: amount,
      title: title.trim(),
    );
    return _store.update((all) => all..add(expense));
  }

  /// Troca o gasto de mesmo id, no mesmo lugar da lista.
  Future<List<HyperfocusExpense>> replace(HyperfocusExpense expense) => _store
      .update((all) => [for (final e in all) e.id == expense.id ? expense : e]);

  Future<List<HyperfocusExpense>> remove(String id) =>
      _store.update((all) => all..removeWhere((e) => e.id == id));
}
