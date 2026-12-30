import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/persistence/async_mutex.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/core/theme/app_theme.dart';
import 'package:noa/core/theme/glass_surface.dart';
import 'package:noa/core/theme/lumen_glass_style.dart';
import 'package:noa/core/time/civil_day.dart';
import 'package:noa/core/time/lumen_day_store.dart';
import 'package:noa/core/widgets/glass_chip.dart';
import 'package:noa/features/routine_mood/domain/mood_entry.dart';
import 'package:noa/features/settings/presentation/settings_screen.dart';
import 'package:noa/features/tasks/data/task_repository.dart';
import 'package:noa/features/tasks/domain/task_item.dart';
import 'package:noa/features/tasks/presentation/task_focus_screen.dart';
import 'package:noa/features/unstuck_assistant/data/unstuck_repository.dart';
import 'package:noa/features/unstuck_assistant/data/unstuck_steps_repository.dart';
import 'package:noa/features/unstuck_assistant/domain/unstuck_context.dart';
import 'package:noa/features/unstuck_assistant/domain/unstuck_own_steps.dart';
import 'package:noa/features/unstuck_assistant/domain/unstuck_session.dart';
import 'package:noa/features/unstuck_assistant/presentation/unstuck_copy.dart';
import 'package:noa/features/unstuck_assistant/presentation/unstuck_providers.dart';
import 'package:noa/features/unstuck_assistant/presentation/unstuck_sheet.dart';
import 'package:noa/features/unstuck_assistant/presentation/unstuck_steps_sheet.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = lookupAppLocalizations(const Locale('pt'));
  const timezone = MethodChannel('flutter_timezone');
  final platforms = TargetPlatformVariant(const {
    TargetPlatform.iOS,
    TargetPlatform.android,
  });

  // A fonte de teste tem letras quadradas, o dobro da largura real: as contas
  // de tela pequena não valeriam. A Noto Sans do app é um pouco mais larga que
  // a do sistema.
  setUpAll(() async {
    final font = File('assets/fonts/NotoSans-Regular.ttf').readAsBytesSync();
    for (final family in ['Roboto', 'CupertinoSystemText']) {
      final loader = FontLoader(family)
        ..addFont(Future.value(ByteData.sublistView(font)));
      await loader.load();
    }
  });

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(timezone, (_) async => 'America/Sao_Paulo');
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(timezone, null);
  });

  /// Relógio da contagem. Anda junto com o `pump`; [skew] simula o tempo que
  /// passou com o app em segundo plano, sem nenhum tique.
  var skew = Duration.zero;
  DateTime clock(WidgetTester tester) =>
      tester.binding.clock.now().toLocal().add(skew);

  MoodEntry checkIn(
    WidgetTester tester, {
    FocusState focus = FocusState.focused,
    EnergyLevel energy = EnergyLevel.balanced,
    bool overload = false,
  }) => MoodEntry(
    id: 'm',
    timestamp: clock(tester).subtract(const Duration(hours: 1)),
    valence: 3,
    energy: energy,
    focus: focus,
    sensoryOverload: overload,
  );

  Future<SharedPreferences> pumpHost(
    WidgetTester tester, {
    required Widget home,
    Map<String, Object> stored = const {},
    MoodEntry? latest,
    List<TaskItem> tasks = const [],
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.light,
    bool reduceMotion = false,
  }) async {
    skew = Duration.zero;
    PersistenceLocks.restartForTest();
    SharedPreferences.setMockInitialValues({
      tasksMigratedKey: true,
      tasksStorageKey: jsonEncode([for (final t in tasks) t.toMap()]),
      if (latest != null) 'noa_mood_entries_v2': jsonEncode([latest.toMap()]),
      ...stored,
    });
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          activeLocaleProvider.overrideWithValue(const Locale('pt', 'BR')),
          lumenTodayProvider.overrideWithValue(civilDay(clock(tester))),
          unstuckClockProvider.overrideWithValue(() => clock(tester)),
        ],
        child: MaterialApp(
          theme: AppTheme.themeFor(
            brightness: brightness,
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
            data: MediaQuery.of(context).copyWith(
              disableAnimations: reduceMotion,
              textScaler: TextScaler.linear(textScale),
            ),
            child: Consumer(
              builder: (context, ref, _) {
                // O Início e o Dia mantêm os check-ins carregados.
                ref.watch(moodEntriesProvider);
                return child!;
              },
            ),
          ),
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return prefs;
  }

  /// A orb anima sem parar: `pumpAndSettle` não assenta com a gaveta aberta.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    // Quadros separados: a rolagem até o passo começa no fim do quadro em que
    // a altura assentou.
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester);
  }

  Future<SharedPreferences> openSheet(
    WidgetTester tester, {
    String? taskTitle,
    String? firstPart,
    Map<String, Object> stored = const {},
    MoodEntry? latest,
    List<TaskItem> tasks = const [],
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.light,
    bool reduceMotion = false,
  }) async {
    final prefs = await pumpHost(
      tester,
      stored: stored,
      latest: latest,
      tasks: tasks,
      size: size,
      textScale: textScale,
      brightness: brightness,
      reduceMotion: reduceMotion,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => UnstuckSheet.show(
              context,
              taskTitle: taskTitle,
              firstPart: firstPart,
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await settle(tester);
    return prefs;
  }

  /// Fecha a gaveta, para a orb e o timer não sobrarem no fim do teste.
  Future<void> closeSheet(WidgetTester tester) async {
    await tester.tapAt(const Offset(10, 10));
    await settle(tester);
    await tester.pump(const Duration(seconds: 4));
    await settle(tester);
    expect(find.byType(UnstuckSheet), findsNothing);
  }

  List<UnstuckSession> sessions(SharedPreferences prefs) =>
      UnstuckRepository(prefs).readSync();

  List<TaskItem> savedTasks(SharedPreferences prefs) => [
    for (final map in jsonDecode(prefs.getString(tasksStorageKey)!) as List)
      TaskItem.fromMap(Map<String, dynamic>.from(map as Map)),
  ];

  Finder chip(UnstuckContext context) =>
      find.widgetWithText(GlassChip, context.label(l10n));

  bool selected(WidgetTester tester, UnstuckContext context) =>
      tester.widget<GlassChip>(chip(context)).selected;

  /// Chega ao passo 3 e liga o minuto.
  Future<void> startMinute(WidgetTester tester, UnstuckContext context) async {
    final steps = lumenUnstuckSteps(l10n, context);
    await tapVisible(tester, find.text(steps[0].action));
    await tapVisible(tester, find.text(steps[1].action));
    await tapVisible(tester, find.text(steps[2].action));
  }

  Future<void> runMinute(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 60));
    await settle(tester);
  }

  group('situação', () {
    for (final context in UnstuckContext.values) {
      testWidgets('${context.name} mostra os próprios passos', (tester) async {
        final prefs = await openSheet(tester);
        expect(find.text(l10n.unstuckContextQuestion), findsOneWidget);
        if (context != UnstuckContext.starting) {
          await tapVisible(tester, chip(context));
        }
        expect(selected(tester, context), isTrue);

        final steps = lumenUnstuckSteps(l10n, context);
        expect(find.text(steps[0].title), findsOneWidget);
        expect(find.text(steps[0].instruction), findsOneWidget);
        await tapVisible(tester, find.text(steps[0].action));
        expect(find.text(steps[1].instruction), findsOneWidget);
        // Um chip só depois do passo 1.
        expect(find.byType(GlassChip), findsOneWidget);
        await tapVisible(tester, find.text(steps[1].action));
        expect(find.text(steps[2].instruction), findsOneWidget);
        expect(sessions(prefs).single.context, context);
        await closeSheet(tester);
      });
    }

    testWidgets('sem check-in abre pronta, sem dizer que alguém escolheu', (
      tester,
    ) async {
      final prefs = await openSheet(tester);
      expect(selected(tester, UnstuckContext.starting), isTrue);
      expect(find.text(l10n.unstuckContextFromCheckIn), findsNothing);
      expect(find.text(l10n.unstuckStep1Instruction), findsOneWidget);
      await closeSheet(tester);
      // Abrir e fechar não vira "Não consigo começar" na linha do dia.
      expect(sessions(prefs).single.context, isNull);
      expect(sessions(prefs).single.completed, isFalse);
    });

    testWidgets('o check-in sugere, e trocar apaga a explicação', (
      tester,
    ) async {
      final prefs = await openSheet(
        tester,
        latest: checkIn(tester, overload: true),
      );
      // Com a situação já sugerida, a gaveta abre com uma escolha só.
      expect(find.byType(GlassChip), findsOneWidget);
      await tapVisible(tester, chip(UnstuckContext.overload));
      expect(selected(tester, UnstuckContext.overload), isTrue);
      expect(find.text(l10n.unstuckContextFromCheckIn), findsOneWidget);
      expect(sessions(prefs).single.context, UnstuckContext.overload);

      await tapVisible(tester, chip(UnstuckContext.drained));
      expect(find.text(l10n.unstuckContextFromCheckIn), findsNothing);
      expect(find.text(l10n.unstuckDrainedStep1Instruction), findsOneWidget);
      expect(sessions(prefs).single.context, UnstuckContext.drained);
      await closeSheet(tester);
    });

    testWidgets('trocar no meio do minuto volta ao passo 1 e zera o timer', (
      tester,
    ) async {
      final prefs = await openSheet(tester);
      await startMinute(tester, UnstuckContext.starting);
      await tester.pump(const Duration(seconds: 20));
      expect(find.text('0:40'), findsOneWidget);

      await tapVisible(tester, chip(UnstuckContext.starting));
      expect(find.byType(GlassChip), findsNWidgets(4));
      await tapVisible(tester, chip(UnstuckContext.scattered));
      expect(find.text(l10n.unstuckScatteredStep1Instruction), findsOneWidget);
      expect(find.text('1:00'), findsOneWidget);

      // O timer antigo parou: o minuto não acaba sozinho.
      await tester.pump(const Duration(seconds: 90));
      expect(find.text('1:00'), findsOneWidget);
      expect(find.text(l10n.unstuckTimerDone), findsNothing);
      expect(sessions(prefs).single.completed, isFalse);
      expect(sessions(prefs).single.context, UnstuckContext.scattered);
      await closeSheet(tester);
    });

    testWidgets('reabrir a escolha e manter a situação não perde o passo', (
      tester,
    ) async {
      await openSheet(tester);
      await tapVisible(tester, find.text(l10n.unstuckStep1Action));
      await tapVisible(tester, chip(UnstuckContext.starting));
      await tapVisible(tester, chip(UnstuckContext.starting));
      expect(find.byType(GlassChip), findsOneWidget);
      expect(find.text(l10n.unstuckStep2Instruction), findsOneWidget);
      await closeSheet(tester);
    });

    testWidgets('passo escrito pela pessoa entra com o título dela', (
      tester,
    ) async {
      await openSheet(
        tester,
        stored: {
          unstuckStepsKey: jsonEncode({
            'starting': {'second': 'Abrir a pasta do projeto'},
          }),
        },
      );
      expect(find.text(l10n.unstuckStep1Title), findsOneWidget);
      await tapVisible(tester, find.text(l10n.unstuckStep1Action));
      expect(find.text(l10n.unstuckCustomStepTitle(2)), findsOneWidget);
      expect(find.text('Abrir a pasta do projeto'), findsOneWidget);
      expect(find.text(l10n.unstuckStep2Action), findsNothing);
      expect(find.text(l10n.unstuckStep1Action), findsOneWidget);
      await closeSheet(tester);
    });
  });

  group('tarefa em foco', () {
    testWidgets('aparece nos passos 2 e 3, com o primeiro micro-passo', (
      tester,
    ) async {
      await openSheet(
        tester,
        taskTitle: 'Imposto de renda',
        firstPart: 'Achar os recibos',
      );
      final task = find.text(l10n.unstuckStepForTask('Imposto de renda'));
      final part = find.text(l10n.unstuckStepFirstPart('Achar os recibos'));
      expect(task, findsNothing);
      await tapVisible(tester, find.text(l10n.unstuckStep1Action));
      expect(task, findsOneWidget);
      expect(part, findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Imposto de renda')), findsOneWidget);
      await tapVisible(tester, find.text(l10n.unstuckStep2Action));
      expect(task, findsOneWidget);
      await closeSheet(tester);
    });

    testWidgets('fica de fora em sobrecarga', (tester) async {
      await openSheet(
        tester,
        taskTitle: 'Imposto de renda',
        latest: checkIn(tester, overload: true),
      );
      await tapVisible(tester, find.text(l10n.unstuckOverloadStep1Action));
      expect(find.text(l10n.unstuckOverloadStep2Instruction), findsOneWidget);
      expect(find.textContaining('Imposto de renda'), findsNothing);
      await closeSheet(tester);
    });

    testWidgets('modo foco passa o primeiro micro-passo não marcado', (
      tester,
    ) async {
      await pumpHost(
        tester,
        tasks: const [
          TaskItem(
            id: 't',
            title: 'Relatório',
            microSteps: ['Abrir o arquivo', 'Escrever o título'],
          ),
        ],
        home: const TaskFocusScreen(taskId: 't'),
      );
      await tapVisible(tester, find.text('Abrir o arquivo'));
      await tapVisible(tester, find.text(l10n.taskFocusUnstuck));
      await tapVisible(tester, find.text(l10n.unstuckStep1Action));
      expect(find.text(l10n.unstuckStepForTask('Relatório')), findsOneWidget);
      expect(
        find.text(l10n.unstuckStepFirstPart('Escrever o título')),
        findsOneWidget,
      );
      await closeSheet(tester);
    });
  });

  group('minuto', () {
    testWidgets('Concluir só libera no zero e a sessão conta ali', (
      tester,
    ) async {
      final prefs = await openSheet(tester);
      await startMinute(tester, UnstuckContext.starting);
      expect(find.text(l10n.unstuckTimerHint), findsOneWidget);

      await tester.tap(find.text(l10n.finishUnstuckButton));
      await settle(tester);
      expect(find.byType(UnstuckSheet), findsOneWidget);

      await runMinute(tester);
      expect(find.text(l10n.unstuckTimerDone), findsOneWidget);
      expect(find.text(l10n.unstuckTimerHint), findsNothing);
      final done = tester.getSemantics(find.text(l10n.unstuckTimerDone));
      expect(done.flagsCollection.isLiveRegion, isTrue);
      expect(sessions(prefs).single.completed, isTrue);

      await tester.tap(find.text(l10n.finishUnstuckButton));
      await settle(tester);
      expect(find.byType(UnstuckSheet), findsNothing);
      expect(find.text(l10n.unstuckCongratsSnack), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await settle(tester);
      expect(sessions(prefs), hasLength(1));
    });

    testWidgets('fechar sem Concluir depois do zero ainda conta uma vez', (
      tester,
    ) async {
      final prefs = await openSheet(tester);
      await startMinute(tester, UnstuckContext.starting);
      await runMinute(tester);
      // Outra situação e outro minuto, na mesma abertura.
      await tapVisible(tester, chip(UnstuckContext.starting));
      await tapVisible(tester, chip(UnstuckContext.overload));
      await startMinute(tester, UnstuckContext.overload);
      await runMinute(tester);
      await closeSheet(tester);
      expect(sessions(prefs), hasLength(1));
      expect(sessions(prefs).single.completed, isTrue);
    });

    testWidgets('fechar antes do zero não conta e não deixa timer', (
      tester,
    ) async {
      final prefs = await openSheet(tester);
      await startMinute(tester, UnstuckContext.starting);
      await tester.pump(const Duration(seconds: 30));
      await closeSheet(tester);
      await tester.pump(const Duration(seconds: 60));
      expect(sessions(prefs).single.completed, isFalse);
    });

    testWidgets('tempo em segundo plano entra na contagem', (tester) async {
      final prefs = await openSheet(tester);
      await startMinute(tester, UnstuckContext.starting);
      skew = const Duration(seconds: 45);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('0:14'), findsOneWidget);
      skew = const Duration(minutes: 10);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(find.text(l10n.unstuckTimerDone), findsOneWidget);
      expect(sessions(prefs).single.completed, isTrue);
      await closeSheet(tester);
    });
  });

  group('repetir um passo', () {
    Future<SharedPreferences> openQuestion(
      WidgetTester tester, {
      List<TaskItem> tasks = const [],
    }) async {
      final prefs = await openSheet(tester, tasks: tasks);
      await startMinute(tester, UnstuckContext.starting);
      await runMinute(tester);
      await tapVisible(tester, find.text(l10n.unstuckRepeatButton));
      expect(find.text(l10n.unstuckRepeatQuestion), findsOneWidget);
      return prefs;
    }

    final option = unstuckStepAsTask(l10n.unstuckStep1Instruction);

    testWidgets('cria uma tarefa diária sem horário', (tester) async {
      final prefs = await openQuestion(tester);
      await tapVisible(tester, find.text(option));
      final task = savedTasks(prefs).single;
      expect(task.title, option);
      expect(task.recurrence, TaskRecurrence.daily);
      expect(task.timeOfDay, isNull);
      expect(find.text(l10n.unstuckRepeatSaved), findsWidgets);
      // Uma escolha por abertura.
      expect(find.text(l10n.unstuckRepeatButton), findsNothing);
      await closeSheet(tester);
      expect(savedTasks(prefs), hasLength(1));
    });

    testWidgets('não duplica tarefa ativa com o mesmo título', (tester) async {
      final prefs = await openQuestion(
        tester,
        tasks: [
          TaskItem(id: 'a', title: '  ${option.toUpperCase()} '),
          const TaskItem(id: 'b', title: 'Outra'),
        ],
      );
      await tapVisible(tester, find.text(option));
      expect(savedTasks(prefs), hasLength(2));
      expect(find.text(l10n.unstuckRepeatExists), findsWidgets);
      await closeSheet(tester);
    });

    testWidgets('tarefa desligada com o mesmo título não impede', (
      tester,
    ) async {
      final prefs = await openQuestion(
        tester,
        tasks: [TaskItem(id: 'a', title: option, active: false)],
      );
      await tapVisible(tester, find.text(option));
      expect(savedTasks(prefs), hasLength(2));
      await closeSheet(tester);
    });

    testWidgets('Agora não volta ao fim do minuto', (tester) async {
      final prefs = await openQuestion(tester);
      await tapVisible(tester, find.text(l10n.unstuckRepeatSkip));
      expect(find.text(l10n.unstuckTimerDone), findsOneWidget);
      expect(find.text(l10n.unstuckRepeatButton), findsOneWidget);
      expect(savedTasks(prefs), isEmpty);
      await closeSheet(tester);
    });
  });

  group('tela pequena, texto grande e escuro', () {
    for (final reduceMotion in [false, true]) {
      testWidgets(
        'cabe em 320x568 com texto 1.6 (reduzir movimento: $reduceMotion)',
        (tester) async {
          await openSheet(
            tester,
            size: const Size(320, 568),
            textScale: 1.6,
            brightness: Brightness.dark,
            reduceMotion: reduceMotion,
            taskTitle: 'Entregar a declaração do imposto de renda',
            firstPart: 'Achar os recibos do ano passado',
            latest: checkIn(tester, focus: FocusState.scattered),
          );
          double top(String text) => tester.getRect(find.text(text)).top;
          double bottom(String text) => tester.getRect(find.text(text)).bottom;

          // A escolha começa recolhida e o primeiro passo já aparece.
          expect(find.byType(GlassChip), findsOneWidget);
          expect(
            bottom(l10n.unstuckScatteredStep1Title),
            lessThan(top(l10n.unstuckScatteredStep1Action)),
          );
          await tapVisible(tester, chip(UnstuckContext.scattered));
          expect(find.byType(GlassChip), findsNWidgets(4));
          await tapVisible(tester, chip(UnstuckContext.drained));

          // Cada passo traz para a tela o que pede ação, sem a pessoa rolar.
          await tester.tap(find.text(l10n.unstuckDrainedStep1Action));
          await settle(tester);
          await tester.tap(find.text(l10n.unstuckDrainedStep2Action));
          await settle(tester);
          expect(
            bottom(l10n.unstuckDrainedStep3Action),
            lessThan(top(l10n.finishUnstuckButton)),
          );
          await tester.tap(find.text(l10n.unstuckDrainedStep3Action));
          await runMinute(tester);
          expect(
            bottom(l10n.unstuckRepeatButton),
            lessThan(top(l10n.finishUnstuckButton)),
          );
          await tester.tap(find.text(l10n.unstuckRepeatButton));
          await settle(tester);
          expect(top(l10n.unstuckRepeatQuestion), greaterThan(0));
          await tapVisible(tester, find.text(l10n.unstuckRepeatSkip));
          expect(tester.takeException(), isNull);
          await closeSheet(tester);
        },
        variant: platforms,
      );
    }

    testWidgets('com reduzir movimento a orb fica parada', (tester) async {
      await openSheet(tester, reduceMotion: true);
      // Nada anima: a gaveta assenta sozinha.
      await tester.pumpAndSettle();
      expect(find.byType(AnimatedSize), findsNothing);
      await closeSheet(tester);
    });

    testWidgets('o botão do rodapé fica no lugar entre os passos', (
      tester,
    ) async {
      await openSheet(tester);
      final before = tester.getCenter(find.text(l10n.unstuckStep1Action));
      await tapVisible(tester, find.text(l10n.unstuckStep1Action));
      expect(tester.getCenter(find.text(l10n.unstuckStep2Action)), before);
      await closeSheet(tester);
    });
  });

  group('editor de passos', () {
    Future<SharedPreferences> openEditor(
      WidgetTester tester, {
      Map<String, Object> stored = const {},
      Size size = const Size(390, 844),
      double textScale = 1,
      Brightness brightness = Brightness.light,
    }) async {
      final prefs = await pumpHost(
        tester,
        stored: stored,
        size: size,
        textScale: textScale,
        brightness: brightness,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => UnstuckStepsSheet.show(context),
              child: const Text('abrir'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      return prefs;
    }

    Finder save() => find.widgetWithText(ElevatedButton, l10n.saveButton);
    bool canSave(WidgetTester tester) =>
        tester.widget<ElevatedButton>(save()).onPressed != null;
    Finder field(int index) => find.byType(TextField).at(index);

    testWidgets('trocar de situação não perde o texto, e Salvar grava tudo', (
      tester,
    ) async {
      final prefs = await openEditor(tester);
      expect(canSave(tester), isFalse);
      expect(find.text(l10n.unstuckStep1Instruction), findsOneWidget);

      await tester.enterText(field(0), 'Pôr o tênis');
      await tapVisible(tester, chip(UnstuckContext.overload));
      expect(find.text('Pôr o tênis'), findsNothing);
      expect(find.text(l10n.unstuckOverloadStep1Instruction), findsOneWidget);
      await tester.enterText(field(1), 'Fechar a porta');
      await tapVisible(tester, chip(UnstuckContext.starting));
      expect(find.text('Pôr o tênis'), findsOneWidget);

      await tapVisible(tester, save());
      await tester.pumpAndSettle();
      expect(find.byType(UnstuckStepsSheet), findsNothing);
      expect(UnstuckStepsRepository(prefs).readSync(), {
        UnstuckContext.starting: UnstuckOwnSteps(first: 'Pôr o tênis'),
        UnstuckContext.overload: UnstuckOwnSteps(second: 'Fechar a porta'),
      });
    });

    testWidgets('usar os passos do Lumen esvazia só a situação aberta', (
      tester,
    ) async {
      final prefs = await openEditor(
        tester,
        stored: {
          unstuckStepsKey: jsonEncode({
            'starting': {'first': 'A', 'second': 'B'},
            'drained': {'first': 'C'},
          }),
        },
      );
      await tapVisible(tester, find.text(l10n.unstuckStepsRestore));
      expect(find.text('A'), findsNothing);
      // Nada muda no aparelho antes do Salvar.
      expect(UnstuckStepsRepository(prefs).readSync(), hasLength(2));
      await tapVisible(tester, save());
      await tester.pumpAndSettle();
      expect(UnstuckStepsRepository(prefs).readSync(), {
        UnstuckContext.drained: UnstuckOwnSteps(first: 'C'),
      });
    });

    testWidgets('Ajustes abre o editor e avisa que salvou', (tester) async {
      final prefs = await pumpHost(tester, home: const SettingsScreen());
      await tapVisible(tester, find.text(l10n.unstuckStepsSettingsTitle));
      expect(find.byType(UnstuckStepsSheet), findsOneWidget);
      await tester.enterText(field(0), 'Pôr o tênis');
      await tester.pump(const Duration(seconds: 1));
      await tapVisible(tester, save());
      expect(find.byType(UnstuckStepsSheet), findsNothing);
      expect(find.text(l10n.unstuckStepsSaved), findsOneWidget);
      expect(UnstuckStepsRepository(prefs).readSync(), hasLength(1));
      await tester.pump(const Duration(seconds: 4));
      await settle(tester);
    });

    testWidgets('leitor de tela lê o rótulo e o passo do Lumen no campo', (
      tester,
    ) async {
      await openEditor(tester);
      final data = tester.getSemantics(field(0));
      expect(data.label, contains(l10n.unstuckStepsFirstLabel));
      expect(data.label, contains(l10n.unstuckStep1Instruction));
    });

    testWidgets('campo para em 120 caracteres e avisa perto do fim', (
      tester,
    ) async {
      await openEditor(tester);
      await tester.enterText(field(0), 'a' * 90);
      await tester.pump();
      expect(find.textContaining('/120'), findsNothing);
      await tester.enterText(field(0), 'a' * 200);
      await tester.pump();
      expect(find.text('120/120'), findsOneWidget);
      // A gaveta rola até o campo focado um pouco depois do teclado.
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('cabe em 320x568 com texto 1.6, teclado aberto e escuro', (
      tester,
    ) async {
      await openEditor(
        tester,
        size: const Size(320, 568),
        textScale: 1.6,
        brightness: Brightness.dark,
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 253);
      await tester.pumpAndSettle();
      await tapVisible(tester, field(1));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(GlassSheet), findsOneWidget);
    }, variant: platforms);
  });
}
