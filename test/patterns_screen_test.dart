import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/localization/pattern_labels.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/core/theme/app_theme.dart';
import 'package:noa/core/theme/glass_surface.dart';
import 'package:noa/core/theme/lumen_glass_style.dart';
import 'package:noa/core/theme/responsive.dart';
import 'package:noa/core/widgets/async_placeholders.dart';
import 'package:noa/core/widgets/glass_chip.dart';
import 'package:noa/features/sleep_analytics/data/pattern_period_prefs.dart';
import 'package:noa/features/sleep_analytics/domain/pattern_finding.dart';
import 'package:noa/features/sleep_analytics/presentation/pattern_providers.dart';
import 'package:noa/features/sleep_analytics/presentation/patterns_finding_card.dart';
import 'package:noa/features/sleep_analytics/presentation/patterns_last_report.dart';
import 'package:noa/features/sleep_analytics/presentation/patterns_screen.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _consistent = PatternFinding(
  rule: PatternRule.remHardDay,
  outcome: PatternOutcome.hardDay,
  withFactor: PatternGroup(hits: 7, days: 10),
  withoutFactor: PatternGroup(hits: 2, days: 14),
  status: PatternStatus.consistent,
  pValue: 0.0123,
);
const _emerging = PatternFinding(
  rule: PatternRule.lateBedtimeHardDay,
  outcome: PatternOutcome.hardDay,
  withFactor: PatternGroup(hits: 4, days: 7),
  withoutFactor: PatternGroup(hits: 3, days: 16),
  status: PatternStatus.emerging,
  pValue: 0.0812,
);
const _noDifference = PatternFinding(
  rule: PatternRule.workdayOverload,
  outcome: PatternOutcome.overload,
  withFactor: PatternGroup(hits: 3, days: 15),
  withoutFactor: PatternGroup(hits: 1, days: 8),
  status: PatternStatus.noDifference,
);
const _tooFew = PatternFinding(
  rule: PatternRule.hrvHardDay,
  outcome: PatternOutcome.hardDay,
  withFactor: PatternGroup(hits: 1, days: 2),
  withoutFactor: PatternGroup(hits: 1, days: 4),
  status: PatternStatus.tooFewDays,
);

const PatternHealthData _noHealth = (sleep: [], recovery: []);

const _report = PatternReport(
  periodDays: 30,
  checkInDays: 24,
  findings: [_consistent, _emerging, _noDifference, _tooFew],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = lookupAppLocalizations(const Locale('pt'));

  setUp(() {
    debugLumenForceFlutterGlass = true;
    SharedPreferences.setMockInitialValues(const {});
  });

  tearDown(() => debugLumenForceFlutterGlass = false);

  Future<SharedPreferences> pumpScreen(
    WidgetTester tester, {
    required List<Override> overrides,
    Size size = const Size(390, 2400),
    double textScale = 1,
    Brightness brightness = Brightness.light,
    bool reduceMotion = true,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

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
            child: child!,
          ),
          home: const PatternsScreen(),
        ),
      ),
    );
    await tester.pump();
    return prefs;
  }

  Override fixed(int days, AsyncValue<PatternReport> value) =>
      patternReportProvider(days).overrideWithValue(value);

  Finder cardOf(PatternFinding finding) => find.ancestor(
    of: find.text(patternTitle(l10n, finding.rule)),
    matching: find.byType(PatternFindingCard),
  );

  Finder inCard(PatternFinding finding, String text) =>
      find.descendant(of: cardOf(finding), matching: find.text(text));

  List<double> ratesIn(WidgetTester tester, PatternFinding finding) => [
    for (final paint in tester.widgetList<CustomPaint>(
      find.descendant(of: cardOf(finding), matching: find.byType(CustomPaint)),
    ))
      if (paint.painter case final PatternRatePainter painter) painter.rate,
  ];

  testWidgets('padrão consistente e sinal inicial com os números certos', (
    tester,
  ) async {
    await pumpScreen(tester, overrides: [fixed(30, const AsyncData(_report))]);

    expect(find.text(l10n.patternsFoundTitle), findsOneWidget);
    expect(find.text(l10n.patternsCheckInDays(24)), findsOneWidget);

    expect(
      inCard(_consistent, l10n.patternConfidenceConsistent),
      findsOneWidget,
    );
    expect(
      inCard(_consistent, patternSentence(l10n, _consistent)),
      findsOneWidget,
    );
    expect(inCard(_consistent, l10n.patternOutcomeHardDay), findsOneWidget);
    expect(inCard(_consistent, l10n.patternDaysOf(7, 10)), findsOneWidget);
    expect(inCard(_consistent, l10n.patternDaysOf(2, 14)), findsOneWidget);
    expect(inCard(_consistent, l10n.patternsBasedOn(24)), findsOneWidget);
    expect(
      inCard(_consistent, patternAdvice(l10n, _consistent.rule)),
      findsOneWidget,
    );
    expect(
      inCard(_consistent, l10n.patternConfidenceEmergingHint),
      findsNothing,
    );
    expect(ratesIn(tester, _consistent), [0.7, 2 / 14]);

    expect(inCard(_emerging, l10n.patternConfidenceEmerging), findsOneWidget);
    expect(inCard(_emerging, l10n.patternsBasedOn(23)), findsOneWidget);
    expect(
      inCard(_emerging, l10n.patternConfidenceEmergingHint),
      findsOneWidget,
    );
    expect(ratesIn(tester, _emerging), [4 / 7, 3 / 16]);

    // O valor de p fica fora da tela.
    expect(find.textContaining('0,0'), findsNothing);
    expect(find.textContaining('0.0'), findsNothing);
  });

  testWidgets('a confiança muda de ícone, não só de cor', (tester) async {
    await pumpScreen(tester, overrides: [fixed(30, const AsyncData(_report))]);
    IconData iconOf(PatternFinding finding) => tester
        .widget<Icon>(
          find.descendant(
            of: find.descendant(
              of: cardOf(finding),
              matching: find.byType(PatternConfidenceBadge),
            ),
            matching: find.byType(Icon),
          ),
        )
        .icon!;
    expect(iconOf(_consistent), isNot(iconOf(_emerging)));
  });

  testWidgets('comparações sem padrão ficam na lista de baixo', (tester) async {
    await pumpScreen(tester, overrides: [fixed(30, const AsyncData(_report))]);
    expect(find.text(l10n.patternsWatchingTitle), findsOneWidget);
    expect(find.text(l10n.patternWorkdayOverloadTitle), findsOneWidget);
    expect(find.text(l10n.patternNoDifference(23)), findsOneWidget);
    expect(find.text(l10n.patternHrvHardDayTitle), findsOneWidget);
    expect(find.text(l10n.patternTooFewDays(6)), findsOneWidget);
    expect(find.byType(PatternFindingCard), findsNWidgets(2));
  });

  testWidgets('barras, títulos e chips falam com o leitor de tela', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpScreen(tester, overrides: [fixed(30, const AsyncData(_report))]);
    expect(
      find.bySemanticsLabel(
        l10n.patternBarSemantics(l10n.patternRemHardDayWith, 7, 10),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        l10n.patternBarSemantics(l10n.patternRemHardDayWithout, 2, 14),
      ),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(find.text(l10n.patternRemHardDayTitle)),
      isSemantics(isHeader: true),
    );
    final chip = tester.getSemantics(
      find.bySemanticsLabel(l10n.patternsPeriodDays(30)),
    );
    expect(chip, isSemantics(isButton: true, isSelected: true));
    expect(chip.rect.height, greaterThanOrEqualTo(kMinTapTarget));
    semantics.dispose();
  });

  testWidgets('sem padrão: estado vazio e o que está em acompanhamento', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      overrides: [
        fixed(
          30,
          const AsyncData(
            PatternReport(periodDays: 30, checkInDays: 6, findings: [_tooFew]),
          ),
        ),
      ],
    );
    expect(find.text(l10n.patternsEmptyTitle), findsOneWidget);
    expect(
      find.text('${l10n.patternsEmptyBody} ${l10n.patternsEmptyLonger}'),
      findsOneWidget,
    );
    // Sincronização desligada: a tela oferece a conexão que ela pede.
    expect(find.text(l10n.healthSyncConfirmButton), findsOneWidget);
    expect(find.text(l10n.patternsFoundTitle), findsNothing);
    expect(find.text(l10n.patternsWatchingTitle), findsOneWidget);
    expect(find.text(l10n.patternTooFewDays(6)), findsOneWidget);
  });

  testWidgets('sem comparação nenhuma, a lista de baixo some', (tester) async {
    await pumpScreen(
      tester,
      overrides: [fixed(30, const AsyncData(PatternReport.empty))],
    );
    expect(find.text(l10n.patternsEmptyTitle), findsOneWidget);
    expect(find.text(l10n.patternsWatchingTitle), findsNothing);
  });

  testWidgets('carregando mostra skeleton com os chips no lugar', (
    tester,
  ) async {
    await pumpScreen(tester, overrides: [fixed(30, const AsyncLoading())]);
    expect(find.byType(PulseSkeletonBar), findsWidgets);
    expect(find.byType(GlassChip), findsNWidgets(3));
    expect(find.text(l10n.patternsEmptyTitle), findsNothing);
    expect(find.text(l10n.patternsLoadError), findsNothing);
  });

  testWidgets('erro de leitura tem tentar de novo, e a leitura nova aparece', (
    tester,
  ) async {
    var fail = true;
    var reads = 0;
    await pumpScreen(
      tester,
      overrides: [
        patternHealthProvider(30).overrideWith((ref) async {
          reads++;
          if (fail) throw StateError('sem leitura');
          return _noHealth;
        }),
        patternReportProvider(30).overrideWith(
          (ref) =>
              ref.watch(patternHealthProvider(30)).whenData((_) => _report),
        ),
      ],
    );
    await tester.pump();
    expect(find.text(l10n.patternsLoadError), findsOneWidget);
    expect(find.byType(GlassChip), findsNWidgets(3));

    fail = false;
    await tester.tap(find.text(l10n.patternsRetry));
    await tester.pump();
    await tester.pump();
    expect(reads, 2);
    expect(find.text(l10n.patternsLoadError), findsNothing);
    expect(cardOf(_consistent), findsOneWidget);
  });

  testWidgets('puxar para atualizar relê sem trocar os cards por skeleton', (
    tester,
  ) async {
    var sleepReads = 0;
    var recoveryReads = 0;
    var gate = Completer<void>()..complete();
    await pumpScreen(
      tester,
      size: const Size(390, 844),
      reduceMotion: false,
      overrides: [
        sleepHistoryProvider.overrideWith((ref) async {
          sleepReads++;
          return const [];
        }),
        recoveryHistoryProvider.overrideWith((ref) async {
          recoveryReads++;
          return const [];
        }),
        patternHealthProvider(30).overrideWith((ref) async {
          await ref.watch(sleepHistoryProvider.future);
          await ref.watch(recoveryHistoryProvider.future);
          await gate.future;
          return _noHealth;
        }),
        patternReportProvider(30).overrideWith(
          (ref) =>
              ref.watch(patternHealthProvider(30)).whenData((_) => _report),
        ),
      ],
    );
    await tester.pumpAndSettle();
    expect(cardOf(_consistent), findsOneWidget);
    expect((sleepReads, recoveryReads), (1, 1));

    gate = Completer<void>();
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 300),
      1000,
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect((sleepReads, recoveryReads), (2, 2));
    expect(cardOf(_consistent), findsOneWidget);
    expect(find.byType(PulseSkeletonBar), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    expect(cardOf(_consistent), findsOneWidget);
    expect(find.byType(RefreshProgressIndicator), findsNothing);
  });

  test('sono relido pelo Início mantém o último relatório', () async {
    var gate = Completer<void>()..complete();
    final container = ProviderContainer(
      overrides: [
        sleepHistoryProvider.overrideWith((ref) async => const []),
        patternHealthProvider(30).overrideWith((ref) async {
          await ref.watch(sleepHistoryProvider.future);
          await gate.future;
          return _noHealth;
        }),
        patternReportProvider(30).overrideWith(
          (ref) =>
              ref.watch(patternHealthProvider(30)).whenData((_) => _report),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(lastPatternReportProvider(30), (_, _) {});
    expect(container.read(lastPatternReportProvider(30)).isLoading, isTrue);
    await container.read(patternHealthProvider(30).future);
    expect(container.read(lastPatternReportProvider(30)).value, _report);

    // O puxar do Início e a volta ao app invalidam só o sono: o provider
    // original perde o valor até a leitura terminar.
    gate = Completer<void>();
    container.invalidate(sleepHistoryProvider);
    await container.read(sleepHistoryProvider.future);
    await container.pump();
    expect(container.read(patternReportProvider(30)).hasValue, isFalse);
    expect(container.read(lastPatternReportProvider(30)).value, _report);

    gate.complete();
    await container.read(patternHealthProvider(30).future);
    expect(container.read(lastPatternReportProvider(30)).value, _report);
  });

  testWidgets('trocar o período lê o período certo e guarda a escolha', (
    tester,
  ) async {
    final read = <int>[];
    Override spy(int days, AsyncValue<PatternReport> value) =>
        patternReportProvider(days).overrideWith((ref) {
          read.add(days);
          return value;
        });
    final prefs = await pumpScreen(
      tester,
      overrides: [
        spy(14, const AsyncLoading()),
        spy(30, const AsyncData(_report)),
        spy(
          90,
          const AsyncData(PatternReport(periodDays: 90, checkInDays: 71)),
        ),
      ],
    );
    expect(read, [30]);
    final header = tester.getTopLeft(find.byType(GlassChip).first);

    await tester.tap(find.text(l10n.patternsPeriodDays(90)));
    await tester.pump();
    expect(read, [30, 90]);
    expect(find.text(l10n.patternsCheckInDays(71)), findsOneWidget);
    expect(prefs.getInt(patternPeriodKey), 90);

    // Período ainda sem leitura: só os cards viram skeleton.
    await tester.tap(find.text(l10n.patternsPeriodDays(14)));
    await tester.pump();
    expect(read, [30, 90, 14]);
    expect(prefs.getInt(patternPeriodKey), 14);
    expect(find.byType(PulseSkeletonBar), findsWidgets);
    expect(find.text(l10n.patternsIntro), findsOneWidget);
    expect(tester.getTopLeft(find.byType(GlassChip).first), header);
    final selected = [
      for (final chip in tester.widgetList<GlassChip>(find.byType(GlassChip)))
        chip.selected,
    ];
    expect(selected, [true, false, false]);
  });

  testWidgets('a gaveta explica o método em cinco parágrafos', (tester) async {
    await pumpScreen(
      tester,
      size: const Size(390, 1200),
      overrides: [fixed(30, const AsyncData(PatternReport.empty))],
    );
    await tester.tap(find.text(l10n.patternsHowButton));
    await tester.pumpAndSettle();
    expect(find.byType(GlassSheet), findsOneWidget);
    for (final paragraph in [
      l10n.patternsHowDays,
      l10n.patternsHowThreshold,
      l10n.patternsHowConfidence,
      l10n.patternsHowToday,
      l10n.patternsHowCause,
    ]) {
      expect(find.text(paragraph), findsOneWidget);
    }
  });

  testWidgets('as barras crescem uma vez e param com reduzir movimento', (
    tester,
  ) async {
    final overrides = [fixed(30, const AsyncData(_report))];
    await pumpScreen(tester, overrides: overrides, reduceMotion: false);
    expect(ratesIn(tester, _consistent).first, lessThan(0.7));
    await tester.pump(const Duration(milliseconds: 300));
    expect(ratesIn(tester, _consistent).first, 0.7);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpScreen(tester, overrides: overrides);
    expect(ratesIn(tester, _consistent).first, 0.7);
  });

  // Rótulos de todas as regras, no pior caso de largura e de letra.
  final everyRule = PatternReport(
    periodDays: 30,
    checkInDays: 28,
    findings: [
      for (final (i, rule) in PatternRule.values.indexed)
        PatternFinding(
          rule: rule,
          outcome: PatternOutcome.values[i % PatternOutcome.values.length],
          withFactor: const PatternGroup(hits: 10, days: 14),
          withoutFactor: const PatternGroup(hits: 0, days: 14),
          status: i.isEven ? PatternStatus.consistent : PatternStatus.emerging,
        ),
      _noDifference,
      _tooFew,
    ],
  );

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final brightness in Brightness.values) {
      testWidgets('letra 2x em 320 px, ${platform.name} ${brightness.name}', (
        tester,
      ) async {
        debugDefaultTargetPlatformOverride = platform;
        await pumpScreen(
          tester,
          size: const Size(320, 568),
          textScale: 2,
          brightness: brightness,
          overrides: [fixed(30, AsyncData(everyRule))],
        );
        final scrollable = find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first;
        // Percorre a lista inteira: overflow de qualquer card falha aqui.
        await tester.scrollUntilVisible(
          find.text(l10n.patternTooFewDays(6)),
          400,
          scrollable: scrollable,
          maxScrolls: 100,
        );
        expect(tester.takeException(), isNull);

        for (final element
            in find
                .descendant(
                  of: find.byType(CustomScrollView),
                  matching: find.byType(RichText),
                )
                .evaluate()) {
          final box = element.renderObject! as RenderBox;
          final rect = box.localToGlobal(Offset.zero) & box.size;
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(320));
        }
        debugDefaultTargetPlatformOverride = null;
      });
    }
  }
}
