import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../data/expense_repository.dart';
import '../domain/hyperfocus_expense.dart';

final expenseRepositoryProvider = Provider<ExpenseRepository>((ref) {
  return ExpenseRepository(ref.watch(sharedPreferencesProvider));
});

final expensesProvider = FutureProvider<List<HyperfocusExpense>>((ref) {
  return ref.watch(expenseRepositoryProvider).getAll();
});
