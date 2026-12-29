import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/features/routine_mood/domain/routine_snapshot.dart';
import 'package:noa/features/routine_mood/presentation/routine_providers.dart';
import 'package:noa/features/sleep_analytics/domain/pattern_finding.dart';
import 'package:noa/features/sleep_analytics/presentation/pattern_providers.dart';
import 'package:noa/features/therapist_export/presentation/clinical_folder_screen.dart';
import 'package:noa/integrations/health/models/daily_recovery_snapshot.dart';
import 'package:noa/integrations/health/models/sleep_record.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Smoke/widget da Pasta clínica (Fase 0.3): o toggle "Ocultar notas
/// íntimas" existe, começa ligado por padrão (seguro) e, ao desligar,
/// revela a seção "Para a terapia" com pauta/fechamento do snapshot —
/// sem disparar nenhum share real (WhatsApp/PDF ficam intocados).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppLocalizations l10n;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_timezone'),
          (call) async => 'America/Sao_Paulo',
        );
    await initializeDateFormatting('pt');
    l10n = lookupAppLocalizations(const Locale('pt'));
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_timezone'),
          null,
        );
  });

  /// Snapshot de hoje com pauta e fechamento, para o toggle ter algo para
  /// revelar/esconder. Formato igual ao `RoutineSnapshot.toMap()`.
  Map<String, dynamic> snapshotMapOf(DateTime savedAt) => {
    'id': 'snap-intimo',
    'savedAt': savedAt.toIso8601String(),
    'mainFocusAnchor': 'Fechar relatório',
    'eveningReflection': 'Fechei o dia exausto, mas terminei a tarefa.',
    'microHabits': <String>[],
    'completedHabits': <String>[],
    'waterGlasses': 2,
    'tookPrescribedMedication': true,
    'therapistNotes': 'Falar sobre ansiedade antes de dormir.',
  };

  Future<void> pumpClinicalFolder(
    WidgetTester tester, {
    bool sleepFails = false,
    List<Map<String, dynamic>> contacts = const [],
    List<Override> overrides = const [],
    bool settle = true,
  }) async {
    final now = DateTime.now();
    final key = 'noa_daily_routine_${now.year}_${now.month}_${now.day}';
    SharedPreferences.setMockInitialValues({
      'noa_onboarding_done_v1': true,
      key: jsonEncode([snapshotMapOf(now)]),
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('noa_onboarding_done_v1', true);
    await prefs.setString(key, jsonEncode([snapshotMapOf(now)]));
    if (contacts.isNotEmpty) {
      await prefs.setString('noa_care_contacts_v1', jsonEncode(contacts));
      await prefs.setBool('noa_care_contacts_migrated_v1', true);
    }

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          activeLocaleProvider.overrideWithValue(const Locale('pt', 'BR')),
          sleepHistoryProvider.overrideWith(
            (ref) async =>
                sleepFails ? throw StateError('Saúde indisponível') : const [],
          ),
          recoveryHistoryProvider.overrideWith((ref) async => const []),
          recentRoutineSnapshotsProvider.overrideWith(
            (ref) async => [RoutineSnapshot.fromMap(snapshotMapOf(now))],
          ),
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
          home: const ClinicalFolderScreen(),
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
      return;
    }
    // Com o botão girando não há como esperar a tela parar.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('mostra o toggle de notas íntimas, desligado por padrão', (
    tester,
  ) async {
    await pumpClinicalFolder(tester);

    final toggleFinder = find.byType(SwitchListTile);
    expect(toggleFinder, findsOneWidget);
    expect(find.text(l10n.hideIntimateNotes), findsOneWidget);
    expect(find.text(l10n.hideIntimateNotesHelp), findsOneWidget);

    final switchTile = tester.widget<SwitchListTile>(toggleFinder);
    expect(switchTile.value, isTrue);

    // Padrão seguro: pauta/fechamento não aparecem na pasta.
    expect(find.text(l10n.therapyNotesSectionTitle), findsNothing);
  });

  testWidgets(
    'desligar o toggle revela a seção de pauta/fechamento para a terapia',
    (tester) async {
      await pumpClinicalFolder(tester);

      expect(find.text(l10n.therapyNotesSectionTitle), findsNothing);

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      final switchTile = tester.widget<SwitchListTile>(
        find.byType(SwitchListTile),
      );
      expect(switchTile.value, isFalse);

      // Com o toggle desligado, a seção "Para a terapia" aparece com a
      // pauta e o fechamento do snapshot do dia.
      expect(find.text(l10n.therapyNotesSectionTitle), findsOneWidget);
      expect(find.textContaining('Fechei o dia exausto'), findsWidgets);
      expect(
        find.textContaining('Falar sobre ansiedade antes de dormir'),
        findsWidgets,
      );
    },
  );

  testWidgets('religar o toggle esconde de novo a pauta/fechamento', (
    tester,
  ) async {
    await pumpClinicalFolder(tester);

    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(find.text(l10n.therapyNotesSectionTitle), findsOneWidget);

    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();

    final switchTile = tester.widget<SwitchListTile>(
      find.byType(SwitchListTile),
    );
    expect(switchTile.value, isTrue);
    expect(find.text(l10n.therapyNotesSectionTitle), findsNothing);
  });

  testWidgets('mostra chips de estilo do PDF e o botão de compartilhar', (
    tester,
  ) async {
    await pumpClinicalFolder(tester);

    expect(find.text(l10n.pdfStyleSectionLabel), findsOneWidget);
    expect(find.text(l10n.pdfStyleClinicalLabel), findsOneWidget);
    expect(find.text(l10n.pdfStyleLumenLabel), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text(l10n.sharePdfButton),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(l10n.sharePdfButton), findsOneWidget);
    expect(find.text(l10n.viewPdfButton), findsOneWidget);
  });

  testWidgets(
    'Meus profissionais ficam na Pasta mesmo com o app de saúde em erro',
    (tester) async {
      await pumpClinicalFolder(
        tester,
        sleepFails: true,
        contacts: [
          {
            'id': 'c1',
            'role': 'psychiatrist',
            'displayName': 'Dra. Camila',
            'phone': '5511999999999',
            'updatedAt': DateTime(2026, 10, 1).toIso8601String(),
          },
        ],
      );

      expect(find.text(l10n.careContactsSectionTitle), findsOneWidget);
      expect(find.text('Dra. Camila'), findsOneWidget);
      expect(find.text(l10n.careContactAdd), findsOneWidget);
      // O envio some com o erro; os contatos continuam.
      expect(find.text(l10n.sendWhatsAppTitle), findsNothing);
    },
  );

  group('comparação de padrões no export', () {
    const daylight = PatternFinding(
      rule: PatternRule.daylightLowMood,
      outcome: PatternOutcome.lowMood,
      withFactor: PatternGroup(hits: 5, days: 9),
      withoutFactor: PatternGroup(hits: 2, days: 14),
      status: PatternStatus.emerging,
    );
    const alcohol = PatternFinding(
      rule: PatternRule.alcoholRem,
      outcome: PatternOutcome.lowRem,
      withFactor: PatternGroup(hits: 5, days: 6),
      withoutFactor: PatternGroup(hits: 2, days: 20),
      status: PatternStatus.consistent,
    );

    /// Texto que o botão Copiar manda para a área de transferência.
    Future<String?> copyText(WidgetTester tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await tester.ensureVisible(find.text(l10n.copyTextButton));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text(l10n.copyTextButton));
      await tester.pump(const Duration(milliseconds: 200));
      // O aviso de texto copiado some sozinho; sem isso o timer sobra.
      await tester.pump(const Duration(seconds: 5));
      return copied;
    }

    testWidgets(
      'período de 7 dias pede 30 e leva o padrão ao texto e ao card',
      (tester) async {
        final asked = <int>{};
        await pumpClinicalFolder(
          tester,
          overrides: [
            patternReportProvider.overrideWith((ref, days) {
              asked.add(days);
              return AsyncValue.data(
                PatternReport(
                  periodDays: days,
                  checkInDays: 25,
                  findings: const [alcohol, daylight],
                ),
              );
            }),
          ],
        );

        expect(asked, {30});
        expect(find.text('Pouca luz do dia e humor baixo'), findsOneWidget);
        expect(find.text(l10n.patternsExportPeriod(30)), findsOneWidget);

        final text = await copyText(tester);
        expect(text, contains(l10n.waSectionPatterns));
        expect(text, contains(l10n.patternsExportPeriod(30)));
        expect(text, contains('em 5 de 9'));
        expect(text?.toLowerCase(), isNot(contains('álcool')));
      },
    );

    testWidgets('enquanto a comparação carrega, só o envio espera', (
      tester,
    ) async {
      final health = Completer<PatternHealthData>();
      await pumpClinicalFolder(
        tester,
        settle: false,
        overrides: [
          patternHealthProvider.overrideWith((ref, days) => health.future),
        ],
      );

      TextButton copyButton() => tester.widget<TextButton>(
        find.ancestor(
          of: find.text(l10n.copyTextButton),
          matching: find.bySubtype<TextButton>(),
        ),
      );
      expect(copyButton().onPressed, isNull);

      // Período, notas íntimas e a prévia do card continuam respondendo.
      await tester.tap(find.text(l10n.clinicalPeriodDays(14)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text(l10n.weeklyCardLastNDays(14)), findsWidgets);
      await tester.tap(find.byType(SwitchListTile));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text(l10n.therapyNotesSectionTitle), findsOneWidget);

      health.complete((
        sleep: const <SleepRecord>[],
        recovery: const <DailyRecoverySnapshot>[],
      ));
      await tester.pumpAndSettle();
      expect(copyButton().onPressed, isNotNull);
    });

    testWidgets('se a comparação falha, o export segue sem a seção', (
      tester,
    ) async {
      await pumpClinicalFolder(
        tester,
        overrides: [
          patternHealthProvider.overrideWith(
            (ref, days) async => throw StateError('Saúde indisponível'),
          ),
        ],
      );

      final text = await copyText(tester);
      expect(text, contains(l10n.waSectionExecutive));
      expect(text, isNot(contains(l10n.waSectionPatterns)));
    });
  });
}
