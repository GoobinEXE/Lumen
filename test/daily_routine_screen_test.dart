import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/persistence/async_mutex.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/core/theme/glass_surface.dart';
import 'package:noa/features/routine_mood/domain/day_state.dart';
import 'package:noa/features/routine_mood/presentation/daily_routine_screen.dart';
import 'package:noa/features/tasks/domain/task_item.dart';
import 'package:noa/features/tasks/presentation/task_providers.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

const calendarChannel = MethodChannel('dev.prism.lumen/calendar_bridge');

/// Dia: cada bloco grava sozinho, e só a carinha cria check-in.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = lookupAppLocalizations(const Locale('pt'));

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_timezone'),
          (call) async => 'America/Sao_Paulo',
        );
    // Sem acesso ao calendário do aparelho: o card não vira evento.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(calendarChannel, (call) async => false);
    await initializeDateFormatting('pt');
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('flutter_timezone'),
      null,
    );
    messenger.setMockMethodCallHandler(calendarChannel, null);
  });

  Future<SharedPreferences> pumpDay(
    WidgetTester tester, {
    SharedPreferences? reuse,
  }) async {
    if (reuse == null) {
      PersistenceLocks.restartForTest();
      SharedPreferences.setMockInitialValues({
        'noa_onboarding_done_v1': true,
        'noa_calendar_access_prompted': true,
      });
    }
    final prefs = reuse ?? await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        // Chave nova a cada pump: o segundo pump simula reabrir o app.
        key: UniqueKey(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          activeLocaleProvider.overrideWithValue(const Locale('pt', 'BR')),
        ],
        child: MaterialApp(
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
            child: child ?? const SizedBox.shrink(),
          ),
          home: const DailyRoutineScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return prefs;
  }

  ProviderContainer container(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(DailyRoutineScreen)),
  );

  /// Pumps com tempo fixo: a gaveta tem animação contínua, então
  /// `pumpAndSettle` não assenta com ela aberta.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  /// Deixa o Salvar terminar (parte dele espera canal de plataforma, fora do
  /// tempo falso do teste) e o toast sair, sem timer pendente.
  /// Toca no Salvar da gaveta e confere que ela fechou.
  Future<void> tapSave(WidgetTester tester, Finder save) async {
    await tapVisible(tester, save);
    await settle(tester);
    expect(find.byType(GlassSheet), findsNothing);
    // Toast sai antes do fim do teste.
    await tester.pump(const Duration(seconds: 4));
    await settle(tester);
  }

  testWidgets('somar água grava no toque e volta ao reabrir', (tester) async {
    final prefs = await pumpDay(tester);

    await tapVisible(tester, find.byTooltip(l10n.waterAddTooltip));
    await tapVisible(tester, find.byTooltip(l10n.waterAddTooltip));

    expect(container(tester).read(todayDayStateProvider).waterGlasses, 2);
    // Água não é check-in.
    expect(container(tester).read(moodEntriesProvider).value, isEmpty);

    await pumpDay(tester, reuse: prefs);
    expect(container(tester).read(todayDayStateProvider).waterGlasses, 2);
    expect(find.text('500'), findsOneWidget);
  });

  testWidgets('abrir o Dia e mexer nas tarefas não cria check-in', (
    tester,
  ) async {
    await pumpDay(tester);

    final pin = find.byTooltip(l10n.taskDayAnchorTooltip);
    if (pin.evaluate().isNotEmpty) await tapVisible(tester, pin.first);

    expect(container(tester).read(moodEntriesProvider).value, isEmpty);
    expect(container(tester).read(todaySnapshotsProvider).value, isEmpty);
  });

  testWidgets('Des-Trava cita o Foco do dia enquanto ele está por fazer', (
    tester,
  ) async {
    await pumpDay(tester);
    const task = TaskItem(
      id: 'foco',
      title: 'Relatório',
      microSteps: ['Abrir o arquivo'],
    );
    final tasks = container(tester).read(tasksListProvider.notifier);
    await tasks.upsert(task);
    await container(tester)
        .read(routineHealthMirrorProvider.notifier)
        .mergeDayState(mainFocusAnchor: 'Relatório');
    await settle(tester);

    Future<void> openStepTwo() async {
      await tapVisible(tester, find.text(l10n.diaUnstuckOpen));
      await tapVisible(tester, find.text(l10n.unstuckStep1Action));
    }

    Future<void> close() async {
      await tester.tapAt(const Offset(10, 10));
      await settle(tester);
    }

    await openStepTwo();
    expect(find.text(l10n.unstuckStepForTask('Relatório')), findsOneWidget);
    expect(
      find.text(l10n.unstuckStepFirstPart('Abrir o arquivo')),
      findsOneWidget,
    );
    await close();

    // Foco concluído não é o que trava a pessoa.
    await tasks.toggleComplete(task);
    await settle(tester);
    await openStepTwo();
    expect(find.text(l10n.unstuckStep2Instruction), findsOneWidget);
    expect(find.text(l10n.unstuckStepForTask('Relatório')), findsNothing);
    await close();
  });

  testWidgets('a carinha abre o Check-in e o Salvar cria registro e card', (
    tester,
  ) async {
    await pumpDay(tester);

    await tapVisible(tester, find.text(l10n.valenceGood));
    expect(find.text(l10n.checkInSaveButton), findsOneWidget);

    await tapSave(tester, find.text(l10n.checkInSaveButton));

    final entries = container(tester).read(moodEntriesProvider).value!;
    expect(entries, hasLength(1));
    expect(entries.single.valence, 4);
    final cards = await container(tester).read(todaySnapshotsProvider.future);
    expect(cards, hasLength(1));
    expect(cards.single.stateOfMind, isNotNull);
    expect(
      find.text(l10n.checkInLastAt(_hm(entries.single.timestamp))),
      findsOneWidget,
    );
  });

  testWidgets('Salvar nota cria card sem check-in', (tester) async {
    await pumpDay(tester);

    await tapVisible(tester, find.text(l10n.routineNotesWrite));
    final save = find.widgetWithText(
      ElevatedButton,
      l10n.routineNotesSaveButton,
    );
    expect(tester.widget<ElevatedButton>(save).onPressed, isNull);

    await tester.enterText(find.byType(TextField).first, 'Dia puxado');
    await tester.pump();
    await tapSave(tester, save);

    expect(container(tester).read(moodEntriesProvider).value, isEmpty);
    final cards = await container(tester).read(todaySnapshotsProvider.future);
    expect(cards, hasLength(1));
    expect(cards.single.eveningReflection, 'Dia puxado');
    expect(cards.single.stateOfMind, isNull);
    expect(routineCards(cards), hasLength(1));
  });

  testWidgets('checklist de saída marca no toque e volta ao reabrir', (
    tester,
  ) async {
    final prefs = await pumpDay(tester);

    await tapVisible(tester, find.bySemanticsLabel(l10n.exitItemKeys));
    expect(find.text(l10n.exitChecklistCount(1, 6)), findsOneWidget);

    await pumpDay(tester, reuse: prefs);
    await tester.ensureVisible(find.text(l10n.exitChecklistCount(1, 6)));
    expect(find.text(l10n.exitChecklistCount(1, 6)), findsOneWidget);
    // Checklist de saída não é check-in.
    expect(container(tester).read(moodEntriesProvider).value, isEmpty);
  });

  testWidgets('gasto de hiperfoco: vazio, salvar pela gaveta e total do mês', (
    tester,
  ) async {
    await pumpDay(tester);
    await tester.ensureVisible(find.text(l10n.expenseEmpty));
    expect(find.text(l10n.expenseEmpty), findsOneWidget);

    await tapVisible(tester, find.text(l10n.expenseAdd));
    expect(find.byType(GlassSheet), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '49,90');
    await settle(tester);
    await tapSave(tester, find.text(l10n.expenseSave));

    await tester.ensureVisible(find.textContaining('49,90').first);
    expect(find.textContaining('49,90'), findsWidgets);
    expect(find.text(l10n.expenseEmpty), findsNothing);
  });
}

String _hm(DateTime at) =>
    '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
