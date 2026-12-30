import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:noa/core/icons/app_icons.dart';
import 'package:noa/core/localization/pattern_labels.dart';
import 'package:noa/features/sleep_analytics/domain/pattern_finding.dart';
import 'package:noa/features/therapist_export/domain/pdf_report_style.dart';
import 'package:noa/features/therapist_export/presentation/widgets/weekly_summary_card_preview.dart';
import 'package:noa/features/therapist_export/service/therapist_pdf_generator.dart';
import 'package:noa/features/therapist_export/service/whatsapp_text_formatter.dart';
import 'package:noa/l10n/app_localizations.dart';

/// Etapa 3.3 da Fase 3: PDF, WhatsApp e card levam a comparação com os dias, a
/// confiança e o período, e nunca as regras de álcool e cafeína (D4 e D5).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = lookupAppLocalizations(const Locale('pt'));

  const rem = PatternFinding(
    rule: PatternRule.remHardDay,
    outcome: PatternOutcome.hardDay,
    withFactor: PatternGroup(hits: 6, days: 8),
    withoutFactor: PatternGroup(hits: 3, days: 17),
    status: PatternStatus.consistent,
    pValue: 0.01,
  );
  const daylight = PatternFinding(
    rule: PatternRule.daylightLowMood,
    outcome: PatternOutcome.lowMood,
    withFactor: PatternGroup(hits: 5, days: 9),
    withoutFactor: PatternGroup(hits: 2, days: 14),
    status: PatternStatus.emerging,
    pValue: 0.05,
  );
  const alcohol = PatternFinding(
    rule: PatternRule.alcoholRem,
    outcome: PatternOutcome.lowRem,
    withFactor: PatternGroup(hits: 5, days: 6),
    withoutFactor: PatternGroup(hits: 2, days: 20),
    status: PatternStatus.consistent,
    pValue: 0.001,
  );
  const caffeine = PatternFinding(
    rule: PatternRule.caffeineShortNight,
    outcome: PatternOutcome.shortNight,
    withFactor: PatternGroup(hits: 7, days: 11),
    withoutFactor: PatternGroup(hits: 2, days: 13),
    status: PatternStatus.consistent,
    pValue: 0.002,
  );
  const noDifference = PatternFinding(
    rule: PatternRule.exerciseGoodDay,
    outcome: PatternOutcome.goodDay,
    withFactor: PatternGroup(hits: 4, days: 10),
    withoutFactor: PatternGroup(hits: 5, days: 12),
    status: PatternStatus.noDifference,
  );

  PatternReport reportOf(List<PatternFinding> findings, {int days = 30}) =>
      PatternReport(periodDays: days, checkInDays: 25, findings: findings);

  void expectNoAlcoholOrCaffeine(String text) {
    for (final rule in [
      PatternRule.alcoholRem,
      PatternRule.caffeineShortNight,
    ]) {
      expect(text, isNot(contains(patternTitle(l10n, rule))));
    }
    expect(text.toLowerCase(), isNot(contains('álcool')));
    expect(text.toLowerCase(), isNot(contains('cafeína')));
  }

  test('contagem zero não sai como 1 em português', () {
    // O plural do português trata 0 como singular; sem um caso próprio, o
    // resumo dizia "1 registro" para quem não tinha nenhum.
    expect(l10n.waParalysisCount(0), contains('0 registros'));
    expect(l10n.weeklyCardNightsUnder6h(0), '0 noites < 6h');
    expect(l10n.exportDoseSkipped(0), '0 puladas');
  });

  group('WhatsApp', () {
    String message({PatternReport? patterns, int periodDays = 7}) =>
        WhatsappTextFormatter.formatSummary(
          patientName: 'Teste',
          sleepRecords: const [],
          moodEntries: const [],
          periodDays: periodDays,
          patterns: patterns ?? PatternReport.empty,
          l10n: l10n,
        );

    test('resumo de 7 dias leva a comparação de 30, com dias e confiança', () {
      final text = message(patterns: reportOf(const [rem, daylight]));

      expect(
        text,
        contains(
          '*Padrões*\n'
          'Comparação dos últimos 30 dias\n'
          '- *Pouco REM e dias difíceis*: Depois de noites com menos de 1h15 '
          'de REM, você travou ou se esgotou em 6 de 8 dias. Depois das outras '
          'noites, em 3 de 17. (Padrão consistente)\n'
          '- *Pouca luz do dia e humor baixo*: ',
        ),
      );
      expect(text, contains('em 5 de 9'));
      expect(text, contains('em 2 de 14. (Sinal inicial)'));
    });

    test('álcool e cafeína ficam fora mesmo quando são os mais fortes', () {
      final text = message(patterns: reportOf(const [alcohol, caffeine, rem]));

      expect(text, contains('Pouco REM e dias difíceis'));
      expectNoAlcoholOrCaffeine(text);
    });

    test('só álcool e cafeína: a seção não existe', () {
      final text = message(patterns: reportOf(const [alcohol, caffeine]));

      expect(text, isNot(contains(l10n.waSectionPatterns)));
      expect(text, isNot(contains(l10n.patternsExportPeriod(30))));
      expectNoAlcoholOrCaffeine(text);
      expect(text, message());
    });

    test('comparação sem diferença não vira padrão no texto', () {
      final text = message(patterns: reportOf(const [noDifference]));

      expect(text, isNot(contains(l10n.waSectionPatterns)));
      expect(text, isNot(contains('Exercício e dias bons')));
    });
  });

  group('PDF', () {
    Future<List<int>> pdf(PatternReport patterns, PdfReportStyle style) =>
        TherapistPdfGenerator.generateReport(
          patientName: 'Teste',
          sleepRecords: const [],
          moodEntries: const [],
          patterns: patterns,
          style: style,
          l10n: l10n,
        );

    for (final style in PdfReportStyle.values) {
      test('gera nos dois casos no estilo ${style.name}', () async {
        final without = await pdf(PatternReport.empty, style);
        final withPatterns = await pdf(reportOf(const [rem, daylight]), style);

        for (final bytes in [without, withPatterns]) {
          expect(String.fromCharCodes(bytes.take(4)), '%PDF');
        }
        expect(withPatterns.length, greaterThan(without.length));
      });

      test(
        'álcool e cafeína não mudam o arquivo no estilo ${style.name}',
        () async {
          final without = await pdf(PatternReport.empty, style);
          final private = await pdf(reportOf(const [alcohol, caffeine]), style);

          // O conteúdo é comprimido; o mesmo tamanho mostra que nada entrou.
          expect(private.length, without.length);
        },
      );
    }

    test('todas as regras juntas passam de uma página sem erro', () async {
      final all = [
        for (final rule in PatternRule.values)
          PatternFinding(
            rule: rule,
            outcome: PatternOutcome.hardDay,
            withFactor: const PatternGroup(hits: 45, days: 45),
            withoutFactor: const PatternGroup(hits: 10, days: 45),
            status: PatternStatus.consistent,
          ),
      ];
      final bytes = await pdf(
        reportOf(all, days: 90),
        PdfReportStyle.clinicalCalm,
      );
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });

  group('card semanal', () {
    setUpAll(() async {
      // A fonte padrão do teste tem letras de 1 em de largura e acusa estouro
      // que não existe no aparelho.
      await (FontLoader(
        'Roboto',
      )..addFont(rootBundle.load('assets/fonts/NotoSans-Regular.ttf'))).load();
      for (final locale in AppLocalizations.supportedLocales) {
        await initializeDateFormatting(locale.languageCode);
      }
    });

    Future<void> pumpCard(
      WidgetTester tester, {
      required PatternReport patterns,
      Locale locale = const Locale('pt'),
      double width = 390,
      double textScale = 1,
    }) async {
      tester.view.physicalSize = Size(width, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: WeeklySummaryCardPreview(
                repaintKey: GlobalKey(),
                patientName: 'Teste',
                sleepRecords: const [],
                moodEntries: const [],
                patterns: patterns,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    double cardHeight(WidgetTester tester) =>
        tester.getSize(find.byType(WeeklySummaryCardPreview)).height;

    testWidgets('mostra só o primeiro padrão, com a confiança e o período', (
      tester,
    ) async {
      await pumpCard(tester, patterns: reportOf(const [rem, daylight]));

      expect(find.text('Pouco REM e dias difíceis'), findsOneWidget);
      expect(find.text(patternExportText(l10n, rem)), findsOneWidget);
      expect(find.textContaining('(Padrão consistente)'), findsOneWidget);
      expect(find.text('Comparação dos últimos 30 dias'), findsOneWidget);
      expect(find.byIcon(AppIcons.brain), findsOneWidget);
      expect(find.text('Pouca luz do dia e humor baixo'), findsNothing);
    });

    testWidgets('pula álcool e cafeína e usa o próximo padrão', (tester) async {
      await pumpCard(
        tester,
        patterns: reportOf(const [alcohol, caffeine, daylight]),
      );

      expect(find.text('Pouca luz do dia e humor baixo'), findsOneWidget);
      expect(find.textContaining('álcool'), findsNothing);
      expect(find.textContaining('afeína'), findsNothing);
    });

    testWidgets('só álcool e cafeína: o bloco some sem deixar espaço', (
      tester,
    ) async {
      await pumpCard(tester, patterns: PatternReport.empty);
      final empty = cardHeight(tester);

      await pumpCard(tester, patterns: reportOf(const [alcohol, caffeine]));
      expect(find.byIcon(AppIcons.brain), findsNothing);
      expect(find.text(l10n.patternsExportPeriod(30)), findsNothing);
      expect(cardHeight(tester), empty);

      await pumpCard(tester, patterns: reportOf(const [rem]));
      expect(cardHeight(tester), greaterThan(empty));
    });

    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('texto mais longo cabe em tela estreita ($locale)', (
        tester,
      ) async {
        final strings = lookupAppLocalizations(locale);
        final longest =
            [
              for (final rule in PatternRule.values)
                if (rule.exportable)
                  PatternFinding(
                    rule: rule,
                    outcome: PatternOutcome.hardDay,
                    withFactor: const PatternGroup(hits: 45, days: 45),
                    withoutFactor: const PatternGroup(hits: 10, days: 45),
                    status: PatternStatus.consistent,
                  ),
            ].reduce((a, b) {
              int size(PatternFinding f) =>
                  patternExportText(strings, f).length +
                  patternTitle(strings, f.rule).length;
              return size(a) >= size(b) ? a : b;
            });

        for (final scale in [1.0, 2.0]) {
          await pumpCard(
            tester,
            patterns: reportOf([longest], days: 90),
            locale: locale,
            width: 320,
            textScale: scale,
          );
          expect(tester.takeException(), isNull, reason: 'escala $scale');
          final text = find.text(patternExportText(strings, longest));
          expect(text, findsOneWidget);
          expect(
            tester.getRect(find.byType(WeeklySummaryCardPreview)).right,
            greaterThanOrEqualTo(tester.getRect(text).right),
          );
        }
      });
    }
  });
}
