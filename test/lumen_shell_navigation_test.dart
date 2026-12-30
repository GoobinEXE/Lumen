import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/core/theme/lumen_glass_style.dart';
import 'package:noa/core/widgets/glass_app_bar.dart';
import 'package:noa/core/widgets/glass_nav_bar.dart';
import 'package:noa/app/lumen_shell.dart';
import 'package:noa/features/calendar/presentation/routine_calendar_screen.dart';
import 'package:noa/features/home/presentation/home_ficha_screen.dart';
import 'package:noa/features/medications/presentation/medications_screen.dart';
import 'package:noa/features/profile/presentation/profile_screen.dart';
import 'package:noa/features/settings/presentation/settings_screen.dart';
import 'package:noa/features/routine_mood/presentation/daily_routine_screen.dart';
import 'package:noa/features/sleep_analytics/domain/pattern_finding.dart';
import 'package:noa/features/sleep_analytics/presentation/pattern_providers.dart';
import 'package:noa/features/sleep_analytics/presentation/patterns_screen.dart';
import 'package:noa/features/tasks/service/task_notification_bus.dart';
import 'package:noa/features/tasks/presentation/tasks_hub_screen.dart';
import 'package:noa/features/therapist_export/presentation/clinical_folder_screen.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppLocalizations l10n;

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
    l10n = lookupAppLocalizations(const Locale('pt'));
  });

  tearDown(() {
    debugLumenForceFlutterGlass = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_timezone'),
          null,
        );
  });

  Future<void> pumpShell(
    WidgetTester tester, {
    List<Override> overrides = const [],
  }) async {
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          activeLocaleProvider.overrideWithValue(const Locale('pt', 'BR')),
          sleepHistoryProvider.overrideWith((ref) async => const []),
          recoveryHistoryProvider.overrideWith((ref) async => const []),
          ...overrides,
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
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(disableAnimations: true),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: const LumenShell(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  Finder appBarTitle(String title) {
    // Telas empilhadas usam GlassAppBar (PreferredSize), não Material AppBar.
    return find.descendant(
      of: find.byType(GlassAppBar),
      matching: find.text(title),
    );
  }

  bool onScreen(WidgetTester tester, Finder finder) {
    final screen =
        Offset.zero & (tester.view.physicalSize / tester.view.devicePixelRatio);
    for (final element in finder.evaluate()) {
      final box = element.renderObject;
      if (box is! RenderBox || !box.hasSize || !box.attached) continue;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      if (rect.left >= -1 &&
          rect.left < screen.width - 8 &&
          rect.overlaps(screen)) {
        return true;
      }
    }
    return false;
  }

  Finder navLabel(String label) => find.text(label).last;

  /// Leva o alvo para a área tocável (glass overlay fora do caminho).
  /// ListView lazy: arrasta até o alvo existir no tree e ficar tocável.
  Future<void> revealForTap(
    WidgetTester tester,
    Finder target, {
    required Finder scrollable,
  }) async {
    final h = tester.view.physicalSize.height / tester.view.devicePixelRatio;
    for (var i = 0; i < 20; i++) {
      if (target.evaluate().isNotEmpty && onScreen(tester, target)) {
        final box = tester.renderObject(target.first) as RenderBox;
        final center = box.localToGlobal(box.size.center(Offset.zero));
        if (center.dy > 90 && center.dy < h - 100) return;
      }
      await tester.drag(scrollable, const Offset(0, -240));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  testWidgets('abas laterais só montam na primeira visita', (tester) async {
    await pumpShell(tester);

    expect(find.byType(HomeFichaScreen), findsOneWidget);
    expect(find.byType(DailyRoutineScreen), findsNothing);
    expect(find.byType(MedicationsScreen), findsNothing);
    expect(find.byType(ClinicalFolderScreen), findsNothing);

    await tester.tap(navLabel(l10n.navRoutine));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(DailyRoutineScreen), findsOneWidget);
    expect(find.byType(MedicationsScreen), findsNothing);
  });

  /// O avatar do cabeçalho é a única porta do Início para o Perfil.
  Finder homeAvatar() => find
      .descendant(
        of: find.byType(HomeFichaScreen),
        matching: find.byTooltip(l10n.profileTitle).hitTestable(),
      )
      .first;

  testWidgets('push/pop não remonta a GlassNavBar', (tester) async {
    await pumpShell(tester);

    final before = tester.element(find.byType(GlassNavBar));
    await tester.tap(homeAvatar());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final afterPush = tester.element(find.byType(GlassNavBar));
    expect(identical(before, afterPush), isTrue);
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(onScreen(tester, find.byType(ProfileScreen)), isTrue);
    expect(find.text(l10n.profileTitle), findsWidgets);

    Navigator.of(tester.element(find.byType(ProfileScreen))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final afterPop = tester.element(find.byType(GlassNavBar));
    expect(identical(before, afterPop), isTrue);
  });

  testWidgets('toque duplo em Dia não aumenta a pilha', (tester) async {
    await pumpShell(tester);

    await tester.tap(navLabel(l10n.navRoutine));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(navLabel(l10n.navRoutine));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final screen = find.byType(DailyRoutineScreen);
    expect(screen, findsOneWidget);
    expect(onScreen(tester, screen), isTrue);
    expect(Navigator.of(tester.element(screen)).canPop(), isFalse);
  });

  testWidgets('toque em Dia e depois em Remédios mostra Remédios', (
    tester,
  ) async {
    await pumpShell(tester);

    await tester.tap(navLabel(l10n.navRoutine));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(navLabel(l10n.navMeds));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final meds = find.byType(MedicationsScreen);
    final routine = find.byType(DailyRoutineScreen);
    expect(onScreen(tester, meds), isTrue);
    expect(onScreen(tester, routine), isFalse);
  });

  testWidgets('atalho da home troca para a aba Dia', (tester) async {
    await pumpShell(tester);

    final anchor = find.text(l10n.homeDayAnchorTitle);
    final homeScroll = find.descendant(
      of: find.byType(HomeFichaScreen),
      matching: find.byType(Scrollable),
    );
    // Lista da ficha é lazy: com a GlassNavBar flutuante o card fica
    // abaixo do cacheExtent até rolar.
    await tester.scrollUntilVisible(anchor, 300, scrollable: homeScroll);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(anchor);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final screen = find.byType(DailyRoutineScreen);
    expect(onScreen(tester, screen), isTrue);
    expect(Navigator.of(tester.element(screen)).canPop(), isFalse);
  });

  testWidgets('aba Pasta clínica abre as exportações', (tester) async {
    await pumpShell(tester);

    await tester.tap(navLabel(l10n.navClinicalFolder));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final screen = find.byType(ClinicalFolderScreen);
    expect(onScreen(tester, screen), isTrue);
    expect(find.text(l10n.sendWhatsAppTitle), findsWidgets);
  });

  testWidgets('avatar abre o Perfil por cima das abas, com a engrenagem', (
    tester,
  ) async {
    await pumpShell(tester);

    await tester.tap(homeAvatar());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    final profile = find.byType(ProfileScreen);
    expect(onScreen(tester, profile), isTrue);
    // Uma porta para editar (o cartão): sem lápis na app bar.
    expect(
      find.descendant(
        of: profile,
        matching: find.byTooltip(l10n.profileEditButton),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: profile,
        matching: find.byTooltip(l10n.settingsScreenTitle),
      ),
      findsOneWidget,
    );
    // Só o perfil: as seções de ajuste ficam atrás da engrenagem.
    expect(
      find.descendant(
        of: profile,
        matching: find.text(l10n.settingsThemeTitle),
      ),
      findsNothing,
    );
    // A barra de abas fica coberta: volta-se pelo botão.
    expect(find.byType(GlassNavBar).hitTestable(), findsNothing);
  });

  Future<void> settleRoute(WidgetTester tester) async {
    await tester.pump(); // post-frame callbacks (openTasksHub etc.)
    await tester.pump(const Duration(milliseconds: 700));
  }

  testWidgets('a engrenagem do Perfil abre os Ajustes, sem a barra de abas', (
    tester,
  ) async {
    await pumpShell(tester);

    await tester.tap(homeAvatar());
    await settleRoute(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(ProfileScreen),
        matching: find.byTooltip(l10n.settingsScreenTitle),
      ),
    );
    await settleRoute(tester);

    final settings = find.byType(SettingsScreen);
    expect(onScreen(tester, settings), isTrue);
    for (final title in [
      l10n.settingsThemeTitle,
      l10n.settingsLanguageTitle,
      l10n.settingsNotificationsTitle,
    ]) {
      expect(
        find.descendant(of: settings, matching: find.text(title)),
        findsOneWidget,
      );
    }
    expect(find.byType(GlassNavBar).hitTestable(), findsNothing);
  });

  Future<void> openTasksFromDay(WidgetTester tester) async {
    await tester.tap(navLabel(l10n.navRoutine));
    await settleRoute(tester);

    final openTasksButton = find.text(l10n.tasksHubOpenFromDay);
    expect(openTasksButton, findsOneWidget);
    final routineScroll = find
        .descendant(
          of: find.byType(DailyRoutineScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    await revealForTap(tester, openTasksButton, scrollable: routineScroll);
    await tester.tap(openTasksButton);
    await settleRoute(tester);
  }

  NavigatorState navigatorOf(WidgetTester tester, Type screen) =>
      Navigator.of(tester.element(find.byType(screen, skipOffstage: false)));

  testWidgets(
    'botão "Ver todas as tarefas" na Dia empilha o Hub na própria Dia',
    (tester) async {
      await pumpShell(tester);
      await openTasksFromDay(tester);

      final tasksTitle = appBarTitle(l10n.tasksHubTitle);
      expect(onScreen(tester, tasksTitle), isTrue);

      // A Central mora na pilha do Dia: voltar devolve o Dia.
      final navigator = Navigator.of(tester.element(tasksTitle));
      expect(navigator.canPop(), isTrue);
      expect(
        identical(navigator, navigatorOf(tester, DailyRoutineScreen)),
        isTrue,
      );

      navigator.pop();
      await settleRoute(tester);
      expect(onScreen(tester, find.byType(DailyRoutineScreen)), isTrue);
      expect(find.byType(TasksHubScreen), findsNothing);
    },
  );

  testWidgets('a Central de Tarefas sobrevive à troca de aba pela barra', (
    tester,
  ) async {
    await pumpShell(tester);
    await openTasksFromDay(tester);

    await tester.tap(navLabel(l10n.navMeds));
    await settleRoute(tester);
    expect(onScreen(tester, find.byType(MedicationsScreen)), isTrue);

    await tester.tap(navLabel(l10n.navRoutine));
    await settleRoute(tester);
    expect(onScreen(tester, appBarTitle(l10n.tasksHubTitle)), isTrue);

    // Tocar de novo na aba ativa volta à raiz dela.
    await tester.tap(navLabel(l10n.navRoutine));
    await settleRoute(tester);
    expect(find.byType(TasksHubScreen), findsNothing);
    expect(onScreen(tester, find.byType(DailyRoutineScreen)), isTrue);
  });

  testWidgets('voltar do Perfil devolve o Início com a barra de abas', (
    tester,
  ) async {
    await pumpShell(tester);

    await tester.tap(homeAvatar());
    await settleRoute(tester);
    expect(onScreen(tester, find.byType(ProfileScreen)), isTrue);

    final back = MaterialLocalizations.of(
      tester.element(find.byType(ProfileScreen)),
    ).backButtonTooltip;
    await tester.tap(find.byTooltip(back).hitTestable().first);
    await settleRoute(tester);
    expect(find.byType(ProfileScreen), findsNothing);
    expect(onScreen(tester, find.byType(HomeFichaScreen)), isTrue);
    expect(find.byType(GlassNavBar).hitTestable(), findsWidgets);
  });

  testWidgets('atalho abre a aba de destino na raiz sem mexer na origem', (
    tester,
  ) async {
    await pumpShell(tester);
    await openTasksFromDay(tester);

    await tester.tap(navLabel(l10n.navHome));
    await settleRoute(tester);
    final anchor = find.text(l10n.homeDayAnchorTitle);
    final homeScroll = find.descendant(
      of: find.byType(HomeFichaScreen),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(anchor, 300, scrollable: homeScroll);
    await tester.pump();
    await tester.tap(anchor);
    await settleRoute(tester);

    expect(find.byType(TasksHubScreen), findsNothing);
    final routine = find.byType(DailyRoutineScreen);
    expect(onScreen(tester, routine), isTrue);
    expect(Navigator.of(tester.element(routine)).canPop(), isFalse);
  });

  testWidgets('toque na notificação de tarefa abre o Dia na raiz', (
    tester,
  ) async {
    addTearDown(() => TaskNotificationBus.openRoutine.value = 0);
    await pumpShell(tester);
    await openTasksFromDay(tester);
    await tester.tap(navLabel(l10n.navHome));
    await settleRoute(tester);

    TaskNotificationBus.requestOpenRoutine();
    await settleRoute(tester);

    expect(find.byType(TasksHubScreen), findsNothing);
    final routine = find.byType(DailyRoutineScreen);
    expect(onScreen(tester, routine), isTrue);
    expect(Navigator.of(tester.element(routine)).canPop(), isFalse);
  });

  testWidgets('Início só lê: sem profissionais nem porta para Tarefas', (
    tester,
  ) async {
    await pumpShell(tester);

    final home = find.byType(HomeFichaScreen);
    for (final gone in [
      l10n.careContactsSectionTitle,
      l10n.careContactAdd,
      l10n.tasksHubTitle,
    ]) {
      expect(
        find.descendant(
          of: home,
          matching: find.text(gone, skipOffstage: false),
        ),
        findsNothing,
      );
    }
  });

  testWidgets('Ver calendário no Início empilha Meus dias no Início', (
    tester,
  ) async {
    await pumpShell(tester);

    final calendarCard = find.text(l10n.homeOpenCalendar);
    final homeScroll = find.descendant(
      of: find.byType(HomeFichaScreen),
      matching: find.byType(Scrollable),
    );
    await revealForTap(tester, calendarCard, scrollable: homeScroll);
    await tester.tap(calendarCard);
    await settleRoute(tester);

    final calendarTitle = appBarTitle(l10n.routineCalendarTitle);
    expect(onScreen(tester, calendarTitle), isTrue);
    expect(Navigator.of(tester.element(calendarTitle)).canPop(), isTrue);
    expect(find.byType(RoutineCalendarScreen), findsOneWidget);
  });

  testWidgets(
    'tap em Ver todas as tarefas abre sem depender de frame de scroll',
    (tester) async {
      await pumpShell(tester);
      await tester.tap(navLabel(l10n.navRoutine));
      await settleRoute(tester);

      final routine = find.byType(DailyRoutineScreen);
      final openTasksButton = find.text(l10n.tasksHubOpenFromDay);
      final routineScroll = find
          .descendant(of: routine, matching: find.byType(Scrollable))
          .first;
      await revealForTap(tester, openTasksButton, scrollable: routineScroll);
      await tester.pumpAndSettle();

      await tester.tap(openTasksButton);

      expect(Navigator.of(tester.element(routine)).canPop(), isTrue);

      await tester.pump();
      expect(find.byType(TasksHubScreen), findsOneWidget);
      expect(onScreen(tester, appBarTitle(l10n.tasksHubTitle)), isTrue);
    },
  );

  testWidgets('tap em Ver calendário abre sem depender de frame de scroll', (
    tester,
  ) async {
    await pumpShell(tester);

    final home = find.byType(HomeFichaScreen);
    final calendarCard = find.text(l10n.homeOpenCalendar);
    final homeScroll = find.descendant(
      of: home,
      matching: find.byType(Scrollable),
    );
    await revealForTap(tester, calendarCard, scrollable: homeScroll);
    await tester.pumpAndSettle();

    await tester.tap(calendarCard);

    expect(Navigator.of(tester.element(home)).canPop(), isTrue);

    await tester.pump();
    expect(find.byType(RoutineCalendarScreen), findsOneWidget);
    expect(onScreen(tester, appBarTitle(l10n.routineCalendarTitle)), isTrue);
  });

  testWidgets('toques repetidos em Tarefas não empilham vários Hubs', (
    tester,
  ) async {
    await pumpShell(tester);
    await tester.tap(navLabel(l10n.navRoutine));
    await settleRoute(tester);

    final context = tester.element(find.byType(DailyRoutineScreen));
    for (var i = 0; i < 5; i++) {
      openTasksHub(context);
    }
    await settleRoute(tester);

    expect(find.byType(TasksHubScreen), findsOneWidget);
    expect(
      Navigator.of(tester.element(find.byType(TasksHubScreen))).canPop(),
      isTrue,
    );
  });

  group('card Seus padrões', () {
    const finding = PatternFinding(
      rule: PatternRule.remHardDay,
      outcome: PatternOutcome.hardDay,
      withFactor: PatternGroup(hits: 7, days: 10),
      withoutFactor: PatternGroup(hits: 2, days: 14),
      status: PatternStatus.consistent,
    );

    /// Mostra o Início com [value] no card e devolve o título dele.
    Future<Finder> pumpCard(
      WidgetTester tester,
      AsyncValue<PatternReport> value,
    ) async {
      await pumpShell(
        tester,
        overrides: [patternReportProvider(30).overrideWithValue(value)],
      );
      final title = find.descendant(
        of: find.byType(HomeFichaScreen),
        matching: find.text(l10n.homeBrainPatternsTitle),
      );
      await revealForTap(
        tester,
        title,
        scrollable: find.descendant(
          of: find.byType(HomeFichaScreen),
          matching: find.byType(Scrollable),
        ),
      );
      return title;
    }

    testWidgets('mostra o padrão mais forte, e o toque abre a tela na pilha '
        'do Início', (tester) async {
      final title = await pumpCard(
        tester,
        const AsyncData(
          PatternReport(periodDays: 30, checkInDays: 24, findings: [finding]),
        ),
      );
      expect(find.text(l10n.patternRemHardDayTitle), findsOneWidget);
      expect(
        find.text(l10n.patternRemHardDayDesc(7, 10, 2, 14)),
        findsOneWidget,
      );
      expect(find.text(l10n.patternsBasedOn(24)), findsOneWidget);
      expect(find.text(l10n.patternConfidenceConsistent), findsOneWidget);

      await tester.tap(title);
      await settleRoute(tester);

      final screenTitle = appBarTitle(l10n.patternsScreenTitle);
      expect(onScreen(tester, screenTitle), isTrue);
      final navigator = Navigator.of(tester.element(screenTitle));
      expect(navigator.canPop(), isTrue);
      expect(
        identical(navigator, navigatorOf(tester, HomeFichaScreen)),
        isTrue,
      );

      navigator.pop();
      await settleRoute(tester);
      expect(find.byType(PatternsScreen), findsNothing);
      expect(onScreen(tester, find.byType(HomeFichaScreen)), isTrue);
    });

    testWidgets('com menos de 10 dias de check-in diz quantos faltam ler', (
      tester,
    ) async {
      final title = await pumpCard(
        tester,
        const AsyncData(PatternReport(periodDays: 30, checkInDays: 9)),
      );
      expect(find.text(l10n.homePatternsCollecting(9)), findsOneWidget);

      await tester.tap(title);
      await settleRoute(tester);
      expect(find.byType(PatternsScreen), findsOneWidget);
    });

    testWidgets('com 10 dias e sem padrão diz que segue comparando', (
      tester,
    ) async {
      final title = await pumpCard(
        tester,
        const AsyncData(
          PatternReport(
            periodDays: 30,
            checkInDays: 10,
            findings: [
              PatternFinding(
                rule: PatternRule.workdayOverload,
                outcome: PatternOutcome.overload,
                withFactor: PatternGroup(hits: 2, days: 6),
                withoutFactor: PatternGroup(hits: 1, days: 4),
                status: PatternStatus.noDifference,
              ),
            ],
          ),
        ),
      );
      expect(find.text(l10n.homePatternsNoneYet(30)), findsOneWidget);

      await tester.tap(title);
      await settleRoute(tester);
      expect(find.byType(PatternsScreen), findsOneWidget);
    });

    testWidgets('com 10 dias e nada comparado não diz que faltou diferença', (
      tester,
    ) async {
      await pumpCard(
        tester,
        const AsyncData(PatternReport(periodDays: 30, checkInDays: 12)),
      );
      expect(find.text(l10n.homePatternsNoneYet(30)), findsNothing);
      expect(find.text(l10n.homePatternsNeedData), findsOneWidget);
    });

    testWidgets('carregando guarda o lugar, e com erro o toque leva à tela', (
      tester,
    ) async {
      final loading = await pumpCard(tester, const AsyncLoading());
      expect(loading, findsOneWidget);
      expect(find.text(l10n.homePatternsCollecting(0)), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      final title = await pumpCard(
        tester,
        const AsyncError('sem leitura', StackTrace.empty),
      );
      expect(find.text(l10n.patternsLoadError), findsOneWidget);
      await tester.tap(title);
      await settleRoute(tester);
      expect(find.text(l10n.patternsRetry), findsOneWidget);
    });
  });
}
