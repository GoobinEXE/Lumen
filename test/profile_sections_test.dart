import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/features/calendar/presentation/day_digest_providers.dart';
import 'package:noa/features/profile/data/user_profile_repository.dart';
import 'package:noa/features/profile/domain/care_context.dart';
import 'package:noa/features/profile/domain/neurodivergence.dart';
import 'package:noa/features/profile/domain/daily_rhythm.dart';
import 'package:noa/features/profile/domain/user_profile.dart';
import 'package:noa/features/profile/presentation/profile_screen.dart';
import 'package:noa/features/profile/presentation/profile_sections.dart';
import 'package:noa/features/therapist_export/service/care_context_export.dart';
import 'package:noa/features/therapist_export/service/whatsapp_text_formatter.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppLocalizations l10n;

  setUp(() async {
    await initializeDateFormatting('pt');
    l10n = lookupAppLocalizations(const Locale('pt'));
  });

  Future<SharedPreferences> pumpProfile(
    WidgetTester tester, {
    UserProfile? profile,
    Set<DateTime> days = const {},
  }) async {
    SharedPreferences.setMockInitialValues({
      'noa_onboarding_done_v1': true,
      if (profile != null)
        UserProfileRepository.prefsKey: jsonEncode(profile.toMap()),
    });
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          activeLocaleProvider.overrideWithValue(const Locale('pt', 'BR')),
          markedHistoryDaysProvider.overrideWith((ref) async => days),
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
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return prefs;
  }

  testWidgets('perfil vazio: blocos convidam a preencher e não há linha de '
      'uso', (tester) async {
    await pumpProfile(tester);

    expect(find.text(l10n.profileCareTitle), findsOneWidget);
    expect(find.text(l10n.profileCareEmpty), findsOneWidget);
    expect(find.text(l10n.profileRhythmTitle), findsOneWidget);
    expect(find.text(l10n.profileRhythmEmpty), findsOneWidget);
    expect(find.byType(ProfileUsageLine), findsOneWidget);
    expect(find.textContaining('Usando o Lumen'), findsNothing);
  });

  testWidgets('ordem: acompanhamento, ritmo e, por último, o tempo com o '
      'Lumen', (tester) async {
    await pumpProfile(
      tester,
      days: {DateTime(2026, 10, 9), DateTime(2026, 11, 3)},
    );

    final care = tester.getTopLeft(find.text(l10n.profileCareTitle)).dy;
    final rhythm = tester.getTopLeft(find.text(l10n.profileRhythmTitle)).dy;
    final usage = tester.getTopLeft(find.textContaining('Usando o Lumen')).dy;
    expect(care, lessThan(rhythm));
    expect(rhythm, lessThan(usage));
    expect(find.textContaining('2 dias com registro'), findsOneWidget);
  });

  testWidgets('mostra o que foi preenchido', (tester) async {
    await pumpProfile(
      tester,
      profile: UserProfile(
        id: 'p',
        updatedAt: DateTime(2026, 11, 12),
        careContext: const CareContext(
          status: CareStatus.inEvaluation,
          presentation: CarePresentation.combined,
          sinceYear: 2024,
          note: 'A tarde é o pior horário',
        ),
        rhythm: const DailyRhythm(
          wakeTime: '07:00',
          sleepTime: '23:30',
          workDays: [1, 2, 3, 4, 5],
        ),
      ),
    );

    expect(find.text(l10n.careStatusInEvaluation), findsOneWidget);
    expect(find.text(l10n.carePresentationCombined), findsOneWidget);
    expect(find.text(l10n.profileCareSinceValue(2024)), findsOneWidget);
    expect(find.text('A tarde é o pior horário'), findsOneWidget);
    expect(
      find.text(l10n.profileRhythmPlannedHoursMinutes(7, 30)),
      findsOneWidget,
    );
    expect(find.text('Seg, Ter, Qua, Qui, Sex'), findsOneWidget);
  });

  testWidgets('gaveta do acompanhamento grava e recusa ano inválido', (
    tester,
  ) async {
    final prefs = await pumpProfile(tester);

    await tester.tap(find.text(l10n.profileCareEmpty));
    await tester.pumpAndSettle();
    expect(find.byType(CareEditSheet), findsOneWidget);
    // O tipo é do TDAH: só aparece com TDAH marcado.
    expect(find.text(l10n.carePresentationInattentive), findsNothing);

    await tester.tap(find.text(l10n.neurodivergenceAnswerYes));
    await tester.pump();
    await tester.tap(find.text(l10n.neurodivergenceAdhd));
    await tester.pump();
    await tester.tap(find.text(l10n.neurodivergenceDyslexia));
    await tester.pump();
    await tester.tap(find.text(l10n.careStatusDiagnosed));
    await tester.tap(find.text(l10n.carePresentationInattentive));
    await tester.enterText(
      find.widgetWithText(TextField, l10n.profileCareSinceLabel),
      '1900',
    );
    await tester.pump();
    expect(
      find.text(l10n.profileCareSinceInvalid(1950, DateTime.now().year)),
      findsOneWidget,
    );
    final save = find.widgetWithText(FilledButton, l10n.profileEditSave);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    await tester.enterText(
      find.widgetWithText(TextField, l10n.profileCareSinceLabel),
      '2021',
    );
    await tester.pump();
    await tester.tap(save);
    await tester.pumpAndSettle();

    final saved = UserProfile.fromMap(
      jsonDecode(prefs.getString(UserProfileRepository.prefsKey)!)
          as Map<String, dynamic>,
    );
    expect(saved.careContext.neurodivergenceAnswer, NeurodivergenceAnswer.yes);
    expect(saved.careContext.declaredNeurodivergences, {
      Neurodivergence.adhd,
      Neurodivergence.dyslexia,
    });
    expect(saved.careContext.status, CareStatus.diagnosed);
    expect(saved.careContext.presentation, CarePresentation.inattentive);
    expect(saved.careContext.sinceYear, 2021);
    expect(find.byType(CareEditSheet), findsNothing);
  });

  testWidgets('gaveta do ritmo grava os dias escolhidos', (tester) async {
    final prefs = await pumpProfile(tester);

    await tester.tap(find.text(l10n.profileRhythmEmpty));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.weekdayMonShort));
    await tester.tap(find.text(l10n.weekdayWedShort));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, l10n.profileEditSave));
    await tester.pumpAndSettle();

    final saved = UserProfile.fromMap(
      jsonDecode(prefs.getString(UserProfileRepository.prefsKey)!)
          as Map<String, dynamic>,
    );
    expect(saved.rhythm.workDays, [1, 3]);
  });

  group('acompanhamento no export', () {
    const care = CareContext(
      status: CareStatus.inEvaluation,
      presentation: CarePresentation.combined,
      sinceYear: 2024,
      note: 'A tarde é o pior horário',
    );

    test('vazio não gera linha', () {
      expect(
        careContextExportLines(
          CareContext.empty,
          l10n,
          hideIntimateNotes: false,
        ),
        isEmpty,
      );
    });

    test('marca como informado pela pessoa e junta os detalhes', () {
      final lines = careContextExportLines(
        care,
        l10n,
        hideIntimateNotes: false,
      );
      expect(lines.first, l10n.exportCareHeading);
      expect(lines[1], contains(l10n.careStatusInEvaluation));
      expect(lines[1], contains(l10n.carePresentationCombined));
      expect(lines[1], contains('2024'));
      expect(lines.last, l10n.exportCareNote('A tarde é o pior horário'));
    });

    test('notas íntimas ocultas tiram a anotação', () {
      final lines = careContextExportLines(care, l10n, hideIntimateNotes: true);
      expect(lines, hasLength(2));
      expect(lines.join('\n'), isNot(contains('tarde')));
    });

    test('só a anotação, com notas íntimas ocultas, não gera nada', () {
      expect(
        careContextExportLines(
          const CareContext(note: 'algo'),
          l10n,
          hideIntimateNotes: true,
        ),
        isEmpty,
      );
    });
  });

  test('WhatsApp leva o acompanhamento logo depois do cabeçalho', () {
    final lines = careContextExportLines(
      const CareContext(status: CareStatus.diagnosed, sinceYear: 2019),
      l10n,
      hideIntimateNotes: true,
    );
    final text = WhatsappTextFormatter.formatSummary(
      patientName: 'Ana',
      sleepRecords: const [],
      moodEntries: const [],
      careLines: lines,
      l10n: l10n,
    );
    final heading = text.indexOf(l10n.exportCareHeading);
    expect(heading, greaterThan(text.indexOf(l10n.waGeneratedBy)));
    expect(heading, lessThan(text.indexOf(l10n.waSectionSleep)));
    expect(text, contains('Desde 2019'));
  });
}
