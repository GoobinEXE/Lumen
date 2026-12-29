import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:noa/core/persistence/async_mutex.dart';
import 'package:noa/core/time/lumen_day.dart';
import 'package:noa/features/calendar/domain/day_digest.dart';
import 'package:noa/features/calendar/domain/day_timeline.dart';
import 'package:noa/features/hyperfocus_expenses/data/expense_repository.dart';
import 'package:noa/features/hyperfocus_expenses/domain/expense_moment.dart';
import 'package:noa/features/hyperfocus_expenses/domain/expense_month.dart';
import 'package:noa/features/hyperfocus_expenses/domain/hyperfocus_expense.dart';
import 'package:noa/features/hyperfocus_expenses/presentation/expense_format.dart';
import 'package:noa/features/therapist_export/domain/atypical_days.dart';
import 'package:shared_preferences/shared_preferences.dart';

HyperfocusExpense expense(
  String id,
  DateTime day,
  double cost, {
  DateTime? at,
  DateTime? createdAt,
}) => HyperfocusExpense(
  id: id,
  createdAt: createdAt ?? DateTime(2026, 12, 20, 15),
  estimatedCost: cost,
  assignedDay: day,
  purchasedAt: at,
  timeUnknown: at == null,
);

DayDigest emptyDigest(DateTime day) => DayDigest(
  day: day,
  checkIns: const [],
  snapshots: const [],
  medicationLogs: const [],
  completedTaskTitles: const [],
);

void main() {
  setUpAll(initializeDateFormatting);

  group('JSON', () {
    test('registro antigo lê igual e grava sem campo novo', () {
      final old = {
        'id': 'a',
        'createdAt': '2026-12-05T00:40:00.000',
        'day': '2026-12-04',
        'estimatedCost': 120,
        'title': 'Tintas',
        'hyperfocusCategory': '',
        'status': 'purchased',
        'savedAmount': 0,
      };
      final read = HyperfocusExpense.fromMap(old)!;
      expect(read.day, DateTime(2026, 12, 4));
      expect(read.occurredAt, DateTime(2026, 12, 5, 0, 40));
      expect(jsonEncode(read.toMap()), contains('"day":"2026-12-04"'));
      expect(read.toMap().keys, isNot(contains('purchasedAt')));
      expect(read.toMap().keys, isNot(contains('timeUnknown')));
    });

    test('dia e hora da compra sobrevivem ao toMap', () {
      final timed = HyperfocusExpense.fromMap(
        expense(
          'a',
          DateTime(2026, 12, 4),
          10,
          at: DateTime(2026, 12, 5, 0, 40),
        ).toMap(),
      )!;
      expect(timed.day, DateTime(2026, 12, 4));
      expect(timed.occurredAt, DateTime(2026, 12, 5, 0, 40));

      final untimed = HyperfocusExpense.fromMap(
        expense('b', DateTime(2026, 11, 3), 10).toMap(),
      )!;
      expect(untimed.day, DateTime(2026, 11, 3));
      expect(untimed.occurredAt, isNull);
    });
  });

  test(
    'editar troca só o registro certo e guarda a hora do registro',
    () async {
      PersistenceLocks.restartForTest();
      SharedPreferences.setMockInitialValues({});
      final repo = ExpenseRepository(await SharedPreferences.getInstance());
      final at = DateTime(2026, 12, 20, 15);
      await repo.add(amount: 10, at: at);
      final all = await repo.add(amount: 20, at: at, title: 'Tênis');
      await repo.replace(
        all.last
            .withDetails(amount: 25, title: 'Tênis novo')
            .withPurchase(day: DateTime(2026, 12, 18)),
      );

      final saved = await repo.getAll();
      expect(saved.map((e) => e.estimatedCost), [10, 25]);
      expect(saved.last.createdAt, at);
      expect(saved.last.day, DateTime(2026, 12, 18));
      expect(saved.last.occurredAt, isNull);
      expect(saved.last.title, 'Tênis novo');
    },
  );

  group('valor', () {
    test('um separador com três dígitos é milhar', () {
      expect(parseExpenseAmount('1.299'), 1299);
      expect(parseExpenseAmount('1,299'), 1299);
      expect(parseExpenseAmount('1.299.000'), 1299000);
      expect(parseExpenseAmount('1,299,000.50'), 1299000.5);
      expect(parseExpenseAmount('1.299,9'), 1299.9);
      expect(parseExpenseAmount('0,299'), 0.3);
      expect(parseExpenseAmount('1299,90'), 1299.9);
      expect(parseExpenseAmount(',5'), 0.5);
      expect(parseExpenseAmount('12.'), 12);
      expect(parseExpenseAmount('.'), isNull);
      expect(parseExpenseAmount('1,299', decimalDigits: 0), 1299);
    });

    for (final locale in ['pt', 'en', 'es', 'ja']) {
      test('ida e volta em $locale', () {
        final digits = expenseDecimalDigits(locale);
        expect(digits, locale == 'ja' ? 0 : 2);
        for (final value in [
          1.0,
          49.0,
          999.0,
          1000.0,
          1299.0,
          12345.0,
          999999999.0,
          if (digits > 0) ...[0.05, 49.9, 1299.9, 1234567.89, maxExpenseAmount],
        ]) {
          expect(
            parseExpenseAmount(
              expenseAmountInput(value, locale),
              decimalDigits: digits,
            ),
            value,
            reason: '$locale ${expenseAmountInput(value, locale)}',
          );
        }
      });
    }
  });

  group('dia do Lumen', () {
    const clock = LumenDayClock();
    final now = DateTime(2026, 12, 20, 15);
    ExpenseMoment? resolve(int day, int hour, [int minute = 0]) =>
        resolveExpenseMoment(
          clock: clock,
          day: DateTime(2026, 12, day),
          minutesOfDay: hour * 60 + minute,
          now: now,
        );

    test('de dia fica no próprio dia', () {
      expect(resolve(18, 21), (
        day: DateTime(2026, 12, 18),
        at: DateTime(2026, 12, 18, 21),
      ));
    });

    test('madrugada do dia escolhido é do calendário seguinte', () {
      expect(resolve(18, 0, 40), (
        day: DateTime(2026, 12, 18),
        at: DateTime(2026, 12, 19, 0, 40),
      ));
    });

    test('madrugada de hoje, já passada, volta para ontem', () {
      expect(resolve(20, 2), (
        day: DateTime(2026, 12, 19),
        at: DateTime(2026, 12, 20, 2),
      ));
    });

    test('hora que ainda não chegou não vale', () {
      expect(resolve(20, 22), isNull);
    });

    test('acordada depois da meia-noite, agora ainda é ontem', () {
      final late = DateTime(2026, 12, 21, 0, 40);
      expect(
        resolveExpenseMoment(
          clock: clock,
          day: clock.dayOf(late),
          minutesOfDay: 40,
          now: late,
        ),
        (day: DateTime(2026, 12, 20), at: late),
      );
    });
  });

  group('compra anotada depois', () {
    final retro = expense('r', DateTime(2026, 11, 28), 300);
    final timed = expense(
      't',
      DateTime(2026, 11, 28),
      50,
      at: DateTime(2026, 11, 29, 0, 30),
    );

    test('sai do dia do registro e fica sem hora no dia da compra', () {
      final bought = DateTime(2026, 11, 28);
      final noted = DateTime(2026, 12, 20);
      expect(
        buildDayTimeline(digest: emptyDigest(noted), expenses: [retro, timed]),
        isEmpty,
      );
      expect(untimedExpensesOn([retro, timed], noted), isEmpty);
      expect(
        buildDayTimeline(
          digest: emptyDigest(bought),
          expenses: [retro, timed],
        ).single.timestamp,
        DateTime(2026, 11, 29, 0, 30),
      );
      expect(untimedExpensesOn([retro, timed], bought), [retro]);
    });

    test('conta no mês e no dia fora da curva da compra', () {
      expect(expensesTotalForMonth([retro], DateTime(2026, 11)), 300);
      expect(expensesTotalForMonth([retro], DateTime(2026, 12)), 0);
      expect(
        findAtypicalDays(
          start: DateTime(2026, 11, 20),
          end: DateTime(2026, 12, 21),
          expenses: [retro],
        ).single.day,
        DateTime(2026, 11, 28),
      );
    });
  });

  group('mês', () {
    final all = [
      expense('a', DateTime(2026, 12, 3), 100),
      expense('b', DateTime(2026, 12, 3), 50, at: DateTime(2026, 12, 3, 10)),
      expense('c', DateTime(2026, 12, 15), 20),
      expense('d', DateTime(2026, 11, 5), 70),
      expense('e', DateTime(2026, 11, 30), 30),
    ];

    test('mês em andamento compara até o mesmo dia', () {
      final view = buildExpenseMonth(
        all,
        DateTime(2026, 12),
        today: DateTime(2026, 12, 20),
      );
      expect(view.total, 170);
      expect(view.previousTotal, 100);
      expect(view.previousThroughDay, 20);
      expect(view.previousToDate, 70);
      expect(view.weeks.map((w) => w.total), [150, 0, 20, 0, 0]);
      expect(view.weeks.last.lastDay, 31);
      expect(view.days.map((d) => d.day.day), [15, 3]);
      expect(view.days.last.total, 150);
      expect(view.days.last.expenses.map((e) => e.id), ['a', 'b']);
    });

    test('mês fechado compara inteiro; fevereiro tem quatro trechos', () {
      final november = buildExpenseMonth(
        all,
        DateTime(2026, 11),
        today: DateTime(2026, 12, 20),
      );
      expect(november.previousThroughDay, isNull);
      expect(
        buildExpenseMonth(
          all,
          DateTime(2026, 2),
          today: DateTime(2026, 12, 20),
        ).weeks.length,
        4,
      );
      expect(
        buildExpenseMonth(
          all,
          DateTime(2026, 12),
          today: DateTime(2026, 12, 31),
        ).previousThroughDay,
        30,
      );
    });

    test('setas vão do gasto mais antigo ao mês atual', () {
      final range = expenseMonthRange(all, DateTime(2027, 1, 2));
      expect(range.first, DateTime(2026, 11));
      expect(range.last, DateTime(2027));
    });
  });
}
