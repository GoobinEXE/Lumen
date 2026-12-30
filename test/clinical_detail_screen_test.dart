import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/core/time/lumen_day.dart';
import 'package:noa/features/calendar/presentation/day_digest_sheet.dart';
import 'package:noa/features/medications/domain/medication_log.dart';
import 'package:noa/features/medications/presentation/providers/medication_providers.dart';
import 'package:noa/features/routine_mood/data/mood_repository.dart';
import 'package:noa/features/routine_mood/domain/mood_entry.dart';
import 'package:noa/features/routine_mood/domain/routine_snapshot.dart';
import 'package:noa/features/routine_mood/presentation/routine_providers.dart';
import 'package:noa/features/sleep_analytics/domain/pattern_finding.dart';
import 'package:noa/features/sleep_analytics/presentation/pattern_providers.dart';
import 'package:noa/features/sleep_analytics/presentation/patterns_finding_card.dart';
import 'package:noa/features/therapist_export/presentation/clinical_folder_screen.dart';
import 'package:noa/features/therapist_export/presentation/clinical_period_providers.dart';
import 'package:noa/features/therapist_export/presentation/detail/clinical_detail_screen.dart';
import 'package:noa/features/therapist_export/presentation/detail/day_charts.dart';
import 'package:noa/features/therapist_export/presentation/widgets/weekly_summary_card_preview.dart';
import 'package:noa/integrations/health/models/daily_recovery_snapshot.dart';
import 'package:noa/integrations/health/models/sleep_record.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _note = 'Reunião longa demais';
const _reflection = 'Fechei o dia cansado';

/// Lê sem a fila de gravação, que é do processo inteiro e trava quando um
/// teste a deixa pendente no relógio falso dele.
class _FixedMoods extends MoodRepository {
  _FixedMoods(super.prefs, this.entries);

  final List<MoodEntry> entries;

  @override
  Future<List<MoodEntry>> getAllEntries() async => entries;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppLocalizations l10n;
  // De madrugada, o hoje do app ainda é o dia anterior.
  final now = const LumenDayClock().dayOf(DateTime.now());
  DateTime ago(int days, [int hour = 0, int minute = 0]) =>
      DateTime(now.year, now.month, now.day - days, hour, minute);

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_timezone'),
          (call) async => 'America/Sao_Paulo',
        );
    await initializeDateFormatting('pt');
    l10n = lookupAppLocalizations(const Locale('pt'));
  });

  final sleep = [
    for (final day in [1, 2, 4, 10])
      SleepRecord(
        date: ago(day),
        bedtime: ago(day + 1, 23, 40),
        wakeTime: ago(day, 6, 50),
        totalSleep: Duration(minutes: day == 2 ? 320 : 430),
        deepSleep: const Duration(minutes: 60),
        remSleep: Duration(minutes: day == 4 ? 0 : 80),
        lightSleep: const Duration(minutes: 150),
      ),
  ];
  final recovery = [
    for (final day in [1, 2, 3, 5])
      DailyRecoverySnapshot(
        date: ago(day),
        hrvMs: day == 3 ? null : 40.0 + day,
        restingHeartRate: 60.0 + day,
      ),
  ];
  final moods = [
    MoodEntry(
      id: '1',
      timestamp: ago(1, 9),
      valence: 2,
      energy: EnergyLevel.low,
      focus: FocusState.paralyzed,
      sensoryOverload: true,
      note: _note,
    ),
    MoodEntry(
      id: '2',
      timestamp: ago(1, 15),
      valence: 4,
      energy: EnergyLevel.energized,
      focus: FocusState.focused,
      tookMedication: true,
    ),
    MoodEntry(
      id: '3',
      timestamp: ago(3, 20),
      valence: 3,
      energy: EnergyLevel.balanced,
      focus: FocusState.paralyzed,
    ),
    MoodEntry(
      id: '4',
      timestamp: ago(10, 10),
      valence: 5,
      energy: EnergyLevel.hyper,
      focus: FocusState.paralyzed,
    ),
  ];
  final doses = [
    for (var day = 1; day <= 5; day++)
      MedicationLog(
        id: 'd$day',
        medicationId: 'm',
        medicationName: 'Ritalina',
        scheduledTime: ago(day, 8),
        takenAt: day <= 3 ? ago(day, 8, 25) : null,
        skipped: day == 4,
      ),
  ];
  final snapshots = [
    for (var day = 1; day <= 6; day++)
      for (final hour in [9, 19])
        RoutineSnapshot(
          id: 's$day-$hour',
          savedAt: ago(day, hour),
          mainFocusAnchor: 'Tarefa $day-$hour',
          eveningReflection: hour == 19 ? _reflection : '',
          microHabits: const [],
          completedHabits: const {},
          waterGlasses: 3,
          tookPrescribedMedication: false,
        ),
  ];
  const patterns = PatternReport(
    periodDays: 30,
    checkInDays: 25,
    findings: [
      PatternFinding(
        rule: PatternRule.alcoholRem,
        outcome: PatternOutcome.lowRem,
        withFactor: PatternGroup(hits: 5, days: 6),
        withoutFactor: PatternGroup(hits: 2, days: 20),
        status: PatternStatus.consistent,
      ),
      PatternFinding(
        rule: PatternRule.daylightLowMood,
        outcome: PatternOutcome.lowMood,
        withFactor: PatternGroup(hits: 5, days: 9),
        withoutFactor: PatternGroup(hits: 2, days: 14),
        status: PatternStatus.emerging,
      ),
    ],
  );

  Future<void> pump(
    WidgetTester tester, {
    Widget home = const ClinicalFolderScreen(),
    bool withDoses = true,
    bool empty = false,
    bool sleepFails = false,
    List<Override> overrides = const [],
  }) async {
    SharedPreferences.setMockInitialValues({'noa_onboarding_done_v1': true});
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          moodRepositoryProvider.overrideWithValue(
            _FixedMoods(prefs, empty ? const [] : moods),
          ),
          activeLocaleProvider.overrideWithValue(const Locale('pt', 'BR')),
          sleepHistoryProvider.overrideWith(
            (ref) async => sleepFails
                ? throw StateError('Saúde indisponível')
                : empty
                ? const []
                : sleep,
          ),
          recoveryHistoryProvider.overrideWith(
            (ref) async => empty ? const [] : recovery,
          ),
          medicationLogsHistoryProvider.overrideWith(
            (ref) async => empty || !withDoses ? const [] : doses,
          ),
          recentRoutineSnapshotsProvider.overrideWith(
            (ref) async => empty ? const [] : snapshots,
          ),
          patternReportProvider.overrideWith(
            (ref, days) =>
                AsyncValue.data(empty ? PatternReport.empty : patterns),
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
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder block(ClinicalDetail d) => find.byKey(ValueKey(d));
  Finder inDetail(Finder f) =>
      find.descendant(of: find.byType(ClinicalDetailScreen), matching: f);

  Future<void> open(WidgetTester tester, ClinicalDetail d) async {
    await tester.ensureVisible(block(d));
    await tester.pumpAndSettle();
    await tester.tap(block(d));
    await tester.pumpAndSettle();
  }

  Future<void> scrollTo(WidgetTester tester, Finder f) =>
      tester.scrollUntilVisible(
        f,
        200,
        scrollable: inDetail(find.byType(Scrollable)).first,
      );

  for (final d in ClinicalDetail.values) {
    testWidgets('o bloco ${d.name} abre o próprio detalhe', (tester) async {
      await pump(tester, withDoses: d != ClinicalDetail.medicationCheckIn);
      await open(tester, d);
      final screen = tester.widget<ClinicalDetailScreen>(
        find.byType(ClinicalDetailScreen),
      );
      expect(screen.detail, d);
      expect(inDetail(find.text(clinicalDetailTitle(l10n, d))), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Travou repete a contagem do bloco, e o período muda nos dois', (
    tester,
  ) async {
    await pump(tester);
    expect(
      find.descendant(
        of: block(ClinicalDetail.paralysis),
        matching: find.text(l10n.weeklyCardReportsCount(2)),
      ),
      findsOneWidget,
    );
    await open(tester, ClinicalDetail.paralysis);
    expect(
      inDetail(find.text(l10n.clinicalDetailOfCheckIns(2, 3))),
      findsOneWidget,
    );

    await tester.tap(inDetail(find.text(l10n.clinicalPeriodDays(14))));
    await tester.pumpAndSettle();
    expect(
      inDetail(find.text(l10n.clinicalDetailOfCheckIns(3, 4))),
      findsOneWidget,
    );

    Navigator.of(tester.element(find.byType(ClinicalDetailScreen))).pop();
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: block(ClinicalDetail.paralysis),
        matching: find.text(l10n.weeklyCardReportsCount(3)),
      ),
      findsOneWidget,
    );
  });

  testWidgets('toque no gráfico mostra o valor; noite sem leitura é lacuna', (
    tester,
  ) async {
    await pump(tester);
    await open(tester, ClinicalDetail.sleep);
    final bars = inDetail(find.byType(DayBars));
    await scrollTo(tester, bars);
    await tester.pumpAndSettle();
    expect(tester.widget<DayBars>(bars).values.where((v) => v == null), [
      null,
      null,
      null,
      null,
    ]);

    final box = tester.getRect(bars);
    // Hoje, a última coluna, não tem noite lida.
    await tester.tapAt(Offset(box.right - 4, box.top + 60));
    await tester.pumpAndSettle();
    expect(find.text(l10n.clinicalDetailNoReading), findsOneWidget);

    // A coluna ao lado é a de ontem.
    await tester.tapAt(Offset(box.right - 60, box.top + 60));
    await tester.pumpAndSettle();
    expect(find.textContaining('7h 10m · Profundo'), findsOneWidget);
    await tester.tap(find.textContaining('7h 10m · Profundo'));
    await tester.pumpAndSettle();
    expect(find.byType(DayDigestSheet), findsOneWidget);
    expect(
      tester.widget<DayDigestSheet>(find.byType(DayDigestSheet)).day,
      ago(1),
    );
  });

  testWidgets('nota e fechamento seguem Ocultar notas íntimas', (tester) async {
    await pump(tester);
    await open(tester, ClinicalDetail.checkIns);
    await scrollTo(tester, find.text(l10n.clinicalDetailNotesHidden));
    expect(find.textContaining(_note), findsNothing);
    Navigator.of(tester.element(find.byType(ClinicalDetailScreen))).pop();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byType(SwitchListTile));
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    // A nota continua fora do que sai do aparelho.
    final folder = tester.element(find.byType(ClinicalFolderScreen));
    final data = ProviderScope.containerOf(
      folder,
    ).read(clinicalPeriodDataProvider(7));
    expect(data.exportCheckIns.every((e) => e.note == null), isTrue);

    await open(tester, ClinicalDetail.checkIns);
    await scrollTo(tester, inDetail(find.textContaining(_note)));
    Navigator.of(tester.element(find.byType(ClinicalDetailScreen))).pop();
    await tester.pumpAndSettle();
    await open(tester, ClinicalDetail.routine);
    expect(inDetail(find.textContaining(_reflection)), findsWidgets);
    expect(find.text(l10n.clinicalDetailNotesHidden), findsNothing);
  });

  testWidgets('Rotina lista tudo, além das oito linhas do card', (
    tester,
  ) async {
    await pump(tester);
    await open(tester, ClinicalDetail.routine);
    expect(inDetail(find.text(l10n.exportRoutineCount(12))), findsOneWidget);
    await scrollTo(tester, inDetail(find.textContaining('Tarefa 1-19')));
    await scrollTo(tester, inDetail(find.textContaining('Tarefa 6-9')));
    expect(inDetail(find.textContaining(_reflection)), findsNothing);
  });

  testWidgets('Doses conta igual ao bloco e mostra marcado e tomado', (
    tester,
  ) async {
    await pump(tester);
    await open(tester, ClinicalDetail.doses);
    expect(
      inDetail(find.text(l10n.weeklyCardDosesValue(3, 5))),
      findsOneWidget,
    );
    await scrollTo(
      tester,
      find
          .text(
            '${l10n.clinicalDetailDoseScheduled('08:00')} · '
            '${l10n.clinicalDetailDoseTakenAt('08:25')}',
          )
          .first,
    );
  });

  testWidgets('Padrão reaproveita o card e deixa álcool de fora', (
    tester,
  ) async {
    await pump(tester);
    await open(tester, ClinicalDetail.patterns);
    final cards = tester.widgetList<PatternFindingCard>(
      find.byType(PatternFindingCard),
    );
    expect(cards.map((c) => c.finding.rule), [PatternRule.daylightLowMood]);
  });

  for (final d in ClinicalDetail.values) {
    testWidgets('${d.name} sem registro explica o vazio', (tester) async {
      await pump(tester, home: ClinicalDetailScreen(detail: d), empty: true);
      expect(find.textContaining(l10n.patternsEmptyLonger), findsOneWidget);
      expect(find.byType(DayBars), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('erro na leitura oferece tentar de novo', (tester) async {
    await pump(
      tester,
      home: const ClinicalDetailScreen(detail: ClinicalDetail.sleep),
      sleepFails: true,
    );
    expect(find.text(l10n.patternsLoadError), findsOneWidget);
    expect(find.text(l10n.patternsRetry), findsOneWidget);
  });

  testWidgets('a imagem do card não muda com os blocos tocáveis', (
    tester,
  ) async {
    Future<Uint8List> capture({required bool tappable}) async {
      final key = GlobalKey();
      await pump(
        tester,
        home: Scaffold(
          body: SingleChildScrollView(
            child: WeeklySummaryCardPreview(
              repaintKey: key,
              patientName: 'Marcelo',
              sleepRecords: sleep,
              moodEntries: moods,
              recoverySnapshots: recovery,
              patterns: patterns,
              onOpen: tappable ? (_) {} : null,
            ),
          ),
        ),
      );
      expect(find.text(l10n.clinicalDetailHint), findsNothing);
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await tester.runAsync(() async {
        final image = await boundary.toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        return data!.buffer.asUint8List();
      }))!;
    }

    final plain = await capture(tappable: false);
    final tappable = await capture(tappable: true);
    expect(tappable, plain);
  });

  testWidgets('a dica fica fora da área capturada', (tester) async {
    await pump(tester);
    expect(find.text(l10n.clinicalDetailHint), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(WeeklySummaryCardPreview),
        matching: find.text(l10n.clinicalDetailHint),
      ),
      findsNothing,
    );
  });
}
