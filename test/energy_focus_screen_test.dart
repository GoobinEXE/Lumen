import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:noa/app/lumen_shell.dart';
import 'package:noa/core/persistence/async_mutex.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/core/theme/app_theme.dart';
import 'package:noa/core/theme/lumen_glass_style.dart';
import 'package:noa/core/time/civil_day.dart';
import 'package:noa/core/time/lumen_day_store.dart';
import 'package:noa/features/energy_curve/data/energy_view_prefs.dart';
import 'package:noa/features/energy_curve/domain/energy_view.dart';
import 'package:noa/features/energy_curve/presentation/energy_focus_screen.dart';
import 'package:noa/features/energy_curve/presentation/energy_modules.dart';
import 'package:noa/features/energy_curve/presentation/energy_sheets.dart';
import 'package:noa/features/routine_mood/data/mood_repository.dart';
import 'package:noa/features/routine_mood/data/routine_repository.dart';
import 'package:noa/features/routine_mood/domain/mood_entry.dart';
import 'package:noa/features/routine_mood/domain/routine_snapshot.dart';
import 'package:noa/features/state_of_mind/domain/state_of_mind_entry.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _today = DateTime(2026, 12, 28);

MoodEntry _entry(
  String id,
  DateTime at, {
  EnergyLevel energy = EnergyLevel.energized,
  bool overload = false,
}) => MoodEntry(
  id: id,
  timestamp: at,
  valence: 4,
  energy: energy,
  focus: FocusState.scattered,
  sensoryOverload: overload,
  assignedDay: at,
);

final _entries = [
  _entry('hoje-manha', DateTime(2026, 12, 28, 9)),
  _entry(
    'hoje-tarde',
    DateTime(2026, 12, 28, 15),
    energy: EnergyLevel.low,
    overload: true,
  ),
  _entry('antes', DateTime(2026, 12, 8, 10)),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = lookupAppLocalizations(const Locale('pt'));

  setUp(() async {
    debugLumenForceFlutterGlass = true;
    SharedPreferences.setMockInitialValues(const {
      'noa_onboarding_done_v1': true,
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_timezone'),
          (call) async => 'America/Sao_Paulo',
        );
    await initializeDateFormatting('pt');
  });

  tearDown(() {
    debugLumenForceFlutterGlass = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_timezone'),
          null,
        );
  });

  Future<SharedPreferences> pump(
    WidgetTester tester, {
    List<MoodEntry> entries = const [],
    Widget home = const EnergyFocusScreen(),
    Size size = const Size(390, 2600),
  }) async {
    PersistenceLocks.restartForTest();
    final prefs = await SharedPreferences.getInstance();
    for (final entry in entries) {
      await MoodRepository(prefs).addEntry(entry);
    }
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          activeLocaleProvider.overrideWithValue(const Locale('pt', 'BR')),
          lumenTodayProvider.overrideWithValue(_today),
          sleepHistoryProvider.overrideWith((ref) async => const []),
          recoveryHistoryProvider.overrideWith((ref) async => const []),
        ],
        child: MaterialApp(
          theme: AppTheme.themeFor(
            brightness: Brightness.light,
            materialChrome: lumenUsesMaterialChrome(),
          ),
          locale: const Locale('pt', 'BR'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    return prefs;
  }

  testWidgets('o card do Início abre a tela', (tester) async {
    await pump(tester, entries: _entries, home: const LumenShell());
    final open = find.text(l10n.energyFocusOpen);
    await tester.ensureVisible(open);
    await tester.tap(open);
    await tester.pumpAndSettle();
    expect(find.byType(EnergyFocusScreen), findsOneWidget);
    expect(find.text(l10n.energyFocusCount(2)), findsOneWidget);
  });

  testWidgets('troca o período, anda com as setas e lembra a escolha', (
    tester,
  ) async {
    final prefs = await pump(tester, entries: _entries);
    expect(find.text(l10n.energyFocusCount(2)), findsOneWidget);
    IconButton next() => tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.chevron_right_rounded).first,
    );
    expect(next().onPressed, isNull);

    await tester.tap(find.text(l10n.energyFocusPeriodMonth));
    await tester.pumpAndSettle();
    expect(find.text(l10n.energyFocusCount(3)), findsOneWidget);
    expect(find.text(l10n.energyFocusModuleByWeekday), findsOneWidget);
    expect(readEnergyView(prefs).periodKind.name, 'month');

    await tester.tap(find.byTooltip(l10n.energyFocusPrevious));
    await tester.pumpAndSettle();
    expect(find.text(l10n.energyFocusEmptyPeriod), findsOneWidget);
    expect(next().onPressed, isNotNull);
  });

  testWidgets('tocar num dia do mês mostra os valores e abre o dia', (
    tester,
  ) async {
    await pump(tester, entries: _entries);
    await tester.tap(find.text(l10n.energyFocusPeriodMonth));
    await tester.pumpAndSettle();
    final chart = tester.getRect(find.byKey(const Key('energy-main-chart')));
    await tester.tapAt(Offset(chart.right - 1, chart.center.dy));
    await tester.pumpAndSettle();
    // O fim do eixo é 31, ainda sem check-in; arrasta até o dia 28.
    final open = find.text(l10n.energyFocusOpenDay);
    var x = chart.right - 1;
    while (open.evaluate().isEmpty && x > chart.left) {
      x -= 5;
      await tester.tapAt(Offset(x, chart.center.dy));
      await tester.pumpAndSettle();
    }
    await tester.tap(open);
    await tester.pumpAndSettle();
    expect(find.text(l10n.energyFocusCount(2)), findsOneWidget);
    expect(find.text(l10n.energyFocusChartDay), findsOneWidget);
  });

  testWidgets('filtro vale para a tela toda e Limpar desfaz', (tester) async {
    await pump(tester, entries: _entries);
    await tester.tap(find.text(l10n.energyFocusFilters));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(EnergyFilterSheet),
        matching: find.text(l10n.energyFocusPartMorning),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.energyFocusApply));
    await tester.pumpAndSettle();

    expect(find.text(l10n.energyFocusFiltersActive(1)), findsOneWidget);
    expect(find.text(l10n.energyFocusCountFiltered(1, 2)), findsOneWidget);
    expect(find.byType(EnergyCheckInRow), findsOneWidget);

    await tester.tap(find.text(l10n.energyFocusClear));
    await tester.pumpAndSettle();
    expect(find.text(l10n.energyFocusCount(2)), findsOneWidget);
    expect(find.byType(EnergyCheckInRow), findsNWidgets(2));
  });

  testWidgets('esconder um bloco some da tela e fica salvo', (tester) async {
    final prefs = await pump(tester, entries: _entries);
    expect(find.text(l10n.energyFocusModuleFocusStates), findsOneWidget);
    await tester.tap(find.byTooltip(l10n.energyFocusOrganize));
    await tester.pumpAndSettle();
    final sheet = find.byType(EnergyOrganizeSheet);
    await tester.tap(
      find.descendant(
        of: sheet,
        matching: find.text(l10n.energyFocusModuleFocusStates),
      ),
    );
    await tester.pumpAndSettle();
    Navigator.of(tester.element(sheet)).pop();
    await tester.pumpAndSettle();
    expect(find.text(l10n.energyFocusModuleFocusStates), findsNothing);
    expect(readEnergyView(prefs).isVisible(EnergyModule.focusStates), isFalse);
  });

  testWidgets('arrastar muda a ordem dos blocos', (tester) async {
    final prefs = await pump(tester, entries: _entries);
    await tester.tap(find.byTooltip(l10n.energyFocusOrganize));
    await tester.pumpAndSettle();
    final handles = find.byIcon(Icons.drag_handle_rounded);
    final drag = await tester.startGesture(tester.getCenter(handles.first));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 6; i++) {
      await drag.moveBy(const Offset(0, 10));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(readEnergyView(prefs).order.first, isNot(EnergyModule.summary));
  });

  testWidgets('sem nenhum check-in, a tela diz onde começar', (tester) async {
    await pump(tester);
    expect(find.text(l10n.energyFocusEmptyAll), findsOneWidget);
    expect(find.text(l10n.homeGoToCheckIn), findsOneWidget);
    expect(find.byKey(const Key('energy-main-chart')), findsNothing);
  });

  testWidgets('editar grava energia e mantém o humor', (tester) async {
    final prefs = await pump(tester, entries: _entries);
    await tester.tap(find.byType(EnergyCheckInRow).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.energyFocusEdit));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.energyHyper).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.saveButton));
    await tester.pumpAndSettle();
    final saved = (await MoodRepository(
      prefs,
    ).getAllEntries()).firstWhere((e) => e.id == 'hoje-tarde');
    expect(saved.energy, EnergyLevel.hyper);
    expect(saved.valence, 4);
    expect(saved.sensoryOverload, isTrue);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('apagar pede confirmação e leva o card do dia junto', (
    tester,
  ) async {
    PersistenceLocks.restartForTest();
    final at = _entries.first.timestamp;
    final routine = RoutineRepository(await SharedPreferences.getInstance());
    await routine.appendSnapshot(
      RoutineSnapshot(
        id: 'card',
        savedAt: at,
        waterGlasses: 3,
        assignedDay: _today,
        stateOfMind: StateOfMindEntry(
          timestamp: at,
          valence: 0.5,
          kind: StateOfMindKind.momentary,
          source: StateOfMindSource.lumen,
        ),
      ),
    );
    final prefs = await pump(tester, entries: _entries);
    // O mais recente vem primeiro; o das 9 h é o segundo.
    await tester.tap(find.byType(EnergyCheckInRow).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.energyFocusDelete));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.cancelButton));
    await tester.pumpAndSettle();
    expect((await MoodRepository(prefs).getAllEntries()).length, 3);

    await tester.tap(find.text(l10n.energyFocusDelete));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.energyFocusDelete).last);
    await tester.pumpAndSettle();

    expect(
      (await MoodRepository(prefs).getAllEntries()).map((e) => e.id),
      isNot(contains('hoje-manha')),
    );
    final left = RoutineRepository(prefs).getSnapshotsForDate(_today);
    expect(left.where((s) => s.stateOfMind != null), isEmpty);
    // A água que só aquele card guardava continua.
    expect(left.single.waterGlasses, 3);
    expect(find.text(l10n.energyFocusCount(1)), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  group('repositórios', () {
    setUp(PersistenceLocks.restartForTest);

    test('apagar e editar um id que não existe não grava nada', () async {
      final prefs = await SharedPreferences.getInstance();
      final repo = MoodRepository(prefs);
      await repo.addEntry(_entries.first);
      final before = jsonEncode([
        for (final e in await repo.getAllEntries()) e.toMap(),
      ]);
      expect(await repo.deleteEntry('nada'), isFalse);
      expect(await repo.updateEntry(_entries.last), isFalse);
      expect(
        jsonEncode([for (final e in await repo.getAllEntries()) e.toMap()]),
        before,
      );
      expect(await repo.deleteEntry(_entries.first.id), isTrue);
      expect(await repo.getAllEntries(), isEmpty);
    });

    test('card com nota fica, sem o humor; o do app Saúde não muda', () async {
      final prefs = await SharedPreferences.getInstance();
      final repo = RoutineRepository(prefs);
      final at = DateTime(2026, 12, 28, 9);
      RoutineSnapshot card(
        String id,
        StateOfMindSource source,
        DateTime when,
      ) => RoutineSnapshot(
        id: id,
        savedAt: when,
        assignedDay: civilDay(when),
        eveningReflection: source == StateOfMindSource.lumen ? 'nota' : '',
        stateOfMind: StateOfMindEntry(
          timestamp: when,
          valence: 0,
          kind: StateOfMindKind.momentary,
          source: source,
        ),
      );
      final later = at.add(const Duration(hours: 1));
      await repo.appendSnapshot(card('lumen', StateOfMindSource.lumen, at));
      await repo.appendSnapshot(
        card('saude', StateOfMindSource.appleHealth, later),
      );
      await repo.removeCheckInCard(day: _today, timestamp: at);
      await repo.removeCheckInCard(day: _today, timestamp: later);
      final left = {for (final s in repo.getSnapshotsForDate(_today)) s.id: s};
      expect(left['lumen']!.stateOfMind, isNull);
      expect(left['lumen']!.eveningReflection, 'nota');
      expect(left['saude']!.stateOfMind, isNotNull);
    });
  });
}
