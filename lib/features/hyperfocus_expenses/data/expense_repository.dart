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

  Future<List<HyperfocusExpense>> add({
    required double amount,
    required DateTime at,
    DateTime? day,
    String title = '',
  }) {
    final expense = HyperfocusExpense(
      id: _uuid.v4(),
      createdAt: at,
      assignedDay: day,
      estimatedCost: amount,
      title: title.trim(),
    );
    return _store.update((all) => all..add(expense));
  }

  Future<List<HyperfocusExpense>> remove(String id) =>
      _store.update((all) => all..removeWhere((e) => e.id == id));
}
