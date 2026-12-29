import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/persistence/async_mutex.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/core/theme/app_theme.dart';
import 'package:noa/core/theme/glass_surface.dart';
import 'package:noa/core/theme/lumen_glass_style.dart';
import 'package:noa/core/time/lumen_day.dart';
import 'package:noa/core/widgets/lumen_fab.dart';
import 'package:noa/features/calendar/presentation/day_timeline_providers.dart';
import 'package:noa/features/calendar/presentation/day_timeline_view.dart';
import 'package:noa/features/hyperfocus_expenses/data/expense_repository.dart';
import 'package:noa/features/hyperfocus_expenses/domain/hyperfocus_expense.dart';
import 'package:noa/features/hyperfocus_expenses/presentation/expense_format.dart';
import 'package:noa/features/hyperfocus_expenses/presentation/expense_providers.dart';
import 'package:noa/features/hyperfocus_expenses/presentation/expense_row.dart';
import 'package:noa/features/hyperfocus_expenses/presentation/expense_sheet.dart';
import 'package:noa/features/hyperfocus_expenses/presentation/expenses_screen.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = lookupAppLocalizations(const Locale('pt'));
  final today = const LumenDayClock().dayOf(DateTime.now());
  final yesterday = DateTime(today.year, today.month, today.day - 1);
  final lastMonth = DateTime(today.year, today.month - 1, 10);
  final money = expenseCurrency('pt');

  HyperfocusExpense expense(String id, DateTime day, double cost, String t) =>
      HyperfocusExpense(
        id: id,
        createdAt: DateTime.now(),
        estimatedCost: cost,
        title: t,
        assignedDay: day,
        timeUnknown: true,
      );

  setUp(() => debugLumenForceFlutterGlass = true);
  tearDown(() => debugLumenForceFlutterGlass = false);

  Future<SharedPreferences> pump(
    WidgetTester tester,
    Widget home, {
    List<HyperfocusExpense> saved = const [],
    List<Override> overrides = const [],
    Locale locale = const Locale('pt'),
    Size size = const Size(390, 1200),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    // Dentro do teste: a fila de gravação precisa do relógio falso dele.
    PersistenceLocks.restartForTest();
    SharedPreferences.setMockInitialValues({
      if (saved.isNotEmpty)
        hyperfocusExpensesKey: jsonEncode([for (final e in saved) e.toMap()]),
    });
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          activeLocaleProvider.overrideWithValue(locale),
          ...overrides,
        ],
        child: MaterialApp(
          theme: AppTheme.themeFor(
            brightness: brightness,
            materialChrome: lumenUsesMaterialChrome(),
          ),
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return prefs;
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  /// Espera o aviso de salvo em outro dia sair.
  Future<void> drainToast(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 4));
    await settle(tester);
  }

  List<HyperfocusExpense> stored(SharedPreferences prefs) => [
    for (final m in jsonDecode(prefs.getString(hyperfocusExpensesKey)!) as List)
      HyperfocusExpense.fromMap(m as Map<String, dynamic>)!,
  ];

  const summary = Scaffold(
    body: SingleChildScrollView(child: ExpenseSummary()),
  );

  testWidgets('anota uma compra de ontem, sem hora', (tester) async {
    final prefs = await pump(tester, summary);
    await tap(tester, find.text(l10n.expenseAdd));
    await tester.enterText(find.byType(TextField).first, '1.299');
    await settle(tester);
    expect(
      find.text(l10n.expenseAmountPreview(money.format(1299))),
      findsOneWidget,
    );
    await tap(tester, find.text(l10n.expenseDayYesterday));
    await tap(tester, find.text(l10n.expenseSave));

    expect(find.byType(GlassSheet), findsNothing);
    expect(
      find.text(l10n.expenseSavedOn(DateFormat.MMMMd('pt').format(yesterday))),
      findsOneWidget,
    );
    await drainToast(tester);
    final saved = stored(prefs).single;
    expect(saved.estimatedCost, 1299);
    expect(saved.day, yesterday);
    expect(saved.occurredAt, isNull);
    expect(find.byType(ExpenseRow), findsOneWidget);
  });

  testWidgets('valor acima do máximo não salva', (tester) async {
    await pump(tester, summary);
    await tap(tester, find.text(l10n.expenseAdd));
    await tester.enterText(find.byType(TextField).first, '9999999999');
    await settle(tester);
    expect(
      find.text(l10n.expenseAmountTooLarge(money.format(maxExpenseAmount))),
      findsOneWidget,
    );
    expect(
      tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
      isNull,
    );
  });

  testWidgets('outro dia abre o calendário do sistema sem futuro', (
    tester,
  ) async {
    await pump(tester, summary);
    await tap(tester, find.text(l10n.expenseAdd));
    await tap(tester, find.text(l10n.expenseDayOther));
    final dialog = tester.widget<DatePickerDialog>(
      find.byType(DatePickerDialog),
    );
    expect(dialog.lastDate, today);
  });

  testWidgets('editar abre preenchido e guarda o valor intocado', (
    tester,
  ) async {
    final prefs = await pump(
      tester,
      summary,
      saved: [expense('a', today, 1299.9, 'Tênis')],
    );
    await tap(tester, find.text('Tênis'));
    expect(find.text(l10n.expenseEditTitle), findsOneWidget);
    expect(find.text('1.299,90'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Tênis azul');
    await settle(tester);
    await tap(tester, find.text(l10n.expenseSave));

    final saved = stored(prefs).single;
    expect(saved.title, 'Tênis azul');
    expect(saved.estimatedCost, 1299.9);
    expect(saved.day, today);
  });

  testWidgets('mudar o dia de um registro antigo tira a hora da anotação', (
    tester,
  ) async {
    final prefs = await pump(
      tester,
      summary,
      saved: [
        HyperfocusExpense(
          id: 'old',
          createdAt: DateTime(today.year, today.month, today.day, 12),
          estimatedCost: 80,
          title: 'Livro',
        ),
      ],
    );
    await tap(tester, find.text('Livro'));
    expect(find.text('12:00'), findsOneWidget);
    await tap(tester, find.text(l10n.expenseDayYesterday));
    expect(find.text('12:00'), findsNothing);
    await tap(tester, find.text(l10n.expenseSave));
    await drainToast(tester);

    expect(stored(prefs).single.day, yesterday);
    expect(stored(prefs).single.occurredAt, isNull);
  });

  testWidgets('apagar pede confirmação', (tester) async {
    final prefs = await pump(
      tester,
      summary,
      saved: [expense('a', today, 10, 'Caneta')],
    );
    await tap(tester, find.text('Caneta'));
    await tap(tester, find.text(l10n.expenseDelete));
    expect(find.text(l10n.expenseDeleteConfirmTitle), findsOneWidget);
    await tap(tester, find.text(l10n.cancelButton));
    expect(stored(prefs), hasLength(1));

    await tap(tester, find.text(l10n.expenseDelete));
    await tap(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(l10n.expenseDelete),
      ),
    );
    expect(stored(prefs), isEmpty);
    expect(find.byType(GlassSheet), findsNothing);
    expect(find.text(l10n.expenseEmpty), findsOneWidget);
  });

  testWidgets('Ver todos abre a tela e as setas trocam o mês', (tester) async {
    await pump(
      tester,
      summary,
      saved: [
        expense('a', today, 120, 'Tintas'),
        expense('b', today, 30, 'Pincel'),
        expense('c', lastMonth, 77, 'Fone'),
      ],
    );
    await tap(tester, find.text(l10n.expenseSeeAll));
    await tester.pumpAndSettle();

    expect(find.text(l10n.expenseScreenTitle), findsOneWidget);
    // Total do mês e total do dia, que tem dois gastos.
    expect(find.text(money.format(150)), findsNWidgets(2));
    expect(find.text('Tintas'), findsOneWidget);
    expect(find.text('Fone'), findsNothing);

    await tap(tester, find.byTooltip(l10n.expensePreviousMonth));
    expect(find.text('Fone'), findsOneWidget);
    expect(find.text('Tintas'), findsNothing);
    expect(
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byIcon(Icons.chevron_left_rounded),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('vazio tem um botão só para anotar', (tester) async {
    await pump(tester, const ExpensesScreen());
    expect(find.text(l10n.expenseEmpty), findsOneWidget);
    expect(find.byType(LumenFab), findsNothing);
    await tap(tester, find.text(l10n.expenseAdd));
    expect(find.byType(GlassSheet), findsOneWidget);
    await settle(tester);
  });

  testWidgets('erro de leitura oferece tentar de novo', (tester) async {
    await pump(
      tester,
      const ExpensesScreen(),
      overrides: [
        expensesProvider.overrideWith((ref) async => throw StateError('x')),
      ],
    );
    expect(find.text(l10n.expenseLoadError), findsOneWidget);
    expect(find.text(l10n.expenseRetry), findsOneWidget);
  });

  testWidgets('linha do dia mostra a compra sem hora', (tester) async {
    await pump(
      tester,
      Scaffold(body: DayTimelineView(day: lastMonth)),
      saved: [expense('c', lastMonth, 77, 'Fone')],
      overrides: [
        dayTimelineProvider(lastMonth).overrideWith((ref) async => const []),
        deviceEventsProvider((
          lastMonth,
          1,
        )).overrideWith((ref) async => const []),
      ],
    );
    expect(
      find.text(
        l10n.timelineExpenseUntimed(
          l10n.timelineExpenseNamed(money.format(77), 'Fone'),
        ),
      ),
      findsOneWidget,
    );
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('320 px com texto 2x não estoura em $locale', (tester) async {
      final item = expense('a', lastMonth, 123456789, 'Teclado mecânico novo');
      await pump(
        tester,
        const ExpensesScreen(),
        locale: locale,
        size: const Size(320, 700),
        textScale: 2,
        saved: [expense('b', today, 999999999, ''), item],
      );
      expect(tester.takeException(), isNull);
      ExpenseSheet.show(
        tester.element(find.byType(ExpensesScreen)),
        expense: item,
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
