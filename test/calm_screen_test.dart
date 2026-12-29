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
import 'package:noa/core/theme/lumen_glass_style.dart';
import 'package:noa/core/time/lumen_day_store.dart';
import 'package:noa/features/calm/data/calm_repository.dart';
import 'package:noa/features/calm/domain/calm_session.dart';
import 'package:noa/features/calm/domain/calm_technique.dart';
import 'package:noa/features/calm/presentation/calm_copy.dart';
import 'package:noa/features/calm/presentation/calm_day_line.dart';
import 'package:noa/features/calm/presentation/calm_providers.dart';
import 'package:noa/features/calm/presentation/calm_screen.dart';
import 'package:noa/features/calm/presentation/widgets/calm_breathing.dart';
import 'package:noa/features/calm/service/calm_launcher.dart';
import 'package:noa/features/unstuck_assistant/presentation/unstuck_copy.dart';
import 'package:noa/features/unstuck_assistant/domain/unstuck_context.dart';
import 'package:noa/features/unstuck_assistant/presentation/unstuck_sheet.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLauncher extends CalmLauncher {
  _FakeLauncher({required this.works});

  final bool works;
  final calls = <String>[];

  @override
  Future<bool> call(String number) async {
    calls.add(number);
    return works;
  }

  @override
  Future<bool> openPage(Uri page) async => works;
}

void main() {
  final l10n = lookupAppLocalizations(const Locale('pt'));
  final platforms = TargetPlatformVariant(const {
    TargetPlatform.iOS,
    TargetPlatform.android,
  });

  setUpAll(() async {
    final font = File('assets/fonts/NotoSans-Regular.ttf').readAsBytesSync();
    for (final family in ['Roboto', 'CupertinoSystemText']) {
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(font)))).load();
    }
  });

  var skew = Duration.zero;
  final today = DateTime(2026, 12, 27);

  Future<SharedPreferences> pump(
    WidgetTester tester, {
    Widget home = const CalmScreen(),
    Map<String, Object> stored = const {},
    Size size = const Size(390, 844),
    double textScale = 1,
    bool reduceMotion = false,
    Brightness brightness = Brightness.light,
    CalmLauncher? launcher,
    Locale locale = const Locale('pt'),
  }) async {
    skew = Duration.zero;
    PersistenceLocks.restartForTest();
    SharedPreferences.setMockInitialValues(stored);
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          activeLocaleProvider.overrideWithValue(locale),
          lumenTodayProvider.overrideWithValue(today),
          calmClockProvider.overrideWithValue(
            () => tester.binding.clock.now().add(skew),
          ),
          if (launcher != null)
            calmLauncherProvider.overrideWithValue(launcher),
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
              disableAnimations: reduceMotion,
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
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> tap(WidgetTester tester, String text) async {
    final target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await settle(tester);
  }

  List<CalmSession> sessions(SharedPreferences prefs) =>
      CalmRepository(prefs).readSync();

  testWidgets('um toque começa a respiração e guarda a sessão', (tester) async {
    final prefs = await pump(tester);
    await tap(tester, l10n.calmStart);
    expect(find.text(l10n.calmPhaseInhale), findsOneWidget);
    expect(find.text(l10n.calmHelp), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(find.text(l10n.calmPhaseExhale), findsOneWidget);
    final session = sessions(prefs).single;
    expect(session.technique, CalmTechnique.longExhale);
    expect(session.day, today);
    expect(session.completed, isFalse);
  }, variant: platforms);

  testWidgets('parar vale a qualquer momento e a pergunta é opcional', (
    tester,
  ) async {
    final prefs = await pump(tester);
    await tap(tester, l10n.calmStart);
    await tap(tester, l10n.calmStop);
    expect(find.text(l10n.calmEndStopped), findsOneWidget);
    expect(find.text(l10n.calmAsk), findsOneWidget);
    expect(sessions(prefs).single.completed, isFalse);
    expect(sessions(prefs).single.answer, isNull);
  });

  testWidgets('tempo em segundo plano conta e fecha a sessão', (tester) async {
    final prefs = await pump(tester);
    await tap(tester, l10n.calmStart);
    skew = const Duration(minutes: 3);
    await settle(tester);
    expect(find.text(l10n.calmEndDone), findsOneWidget);
    expect(sessions(prefs).single.completed, isTrue);
  });

  testWidgets('pior oferece ajuda e outra técnica, que começa no toque', (
    tester,
  ) async {
    final prefs = await pump(tester);
    await tap(tester, l10n.calmStart);
    await tap(tester, l10n.calmStop);
    await tap(tester, l10n.calmWorse);
    expect(sessions(prefs).single.answer, CalmAnswer.worse);
    expect(find.text(l10n.calmReplyWorse), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, l10n.calmHelp), findsOneWidget);
    await tap(tester, l10n.calmTryOther(l10n.calmTechGrounding));
    expect(find.text(l10n.calmGround5), findsOneWidget);
    expect(sessions(prefs), hasLength(2));
  });

  testWidgets('5-4-3-2-1 anda no toque até o fim', (tester) async {
    final prefs = await pump(
      tester,
      stored: {calmSettingsKey: '{"first":"grounding"}'},
    );
    await tap(tester, l10n.calmStart);
    for (final (_, text) in groundingSteps(l10n)) {
      expect(find.text(text), findsOneWidget);
      await tap(
        tester,
        text == l10n.calmGround1 ? l10n.calmFinish : l10n.calmNext,
      );
    }
    expect(find.text(l10n.calmEndDone), findsOneWidget);
    expect(sessions(prefs).single.completed, isTrue);
  });

  testWidgets('músculos: avisa da dor, aperta, solta e espera o próximo', (
    tester,
  ) async {
    await pump(tester, stored: {calmSettingsKey: '{"first":"muscles"}'});
    await tap(tester, l10n.calmStart);
    expect(find.text(l10n.calmMusclePain), findsOneWidget);
    await tap(tester, l10n.calmMuscleStart);
    expect(find.text(l10n.calmPhaseTense), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text(l10n.calmPhaseRelease), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await settle(tester);
    expect(find.text(l10n.calmMuscleShouldersDesc), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await tap(tester, l10n.calmMuscleSkip);
    }
    expect(find.text(l10n.calmEndDone), findsOneWidget);
  });

  testWidgets('com reduzir movimento fica o texto e a contagem, sem quadros', (
    tester,
  ) async {
    await pump(tester, reduceMotion: true);
    await tap(tester, l10n.calmStart);
    // Sem animação pendente, só o relógio.
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(tester.binding.transientCallbackCount, 0);
    final before = tester.widget<CalmCount>(find.byType(CalmCount)).seconds;
    await tester.pump(const Duration(seconds: 1));
    final after = tester.widget<CalmCount>(find.byType(CalmCount)).seconds;
    expect(after, before - 1);
    await tester.pump(const Duration(seconds: 4));
    expect(find.text(l10n.calmPhaseExhale), findsOneWidget);
  });

  testWidgets('leitor de tela ouve a fase com a duração', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    expect(
      find.bySemanticsLabel('${l10n.calmStart}: ${l10n.calmTechLongExhale}'),
      findsOneWidget,
    );
    await tap(tester, l10n.calmStart);
    expect(
      tester.getSemantics(find.byType(CalmPhaseText)),
      isSemantics(
        label: '${l10n.calmPhaseInhale}, ${l10n.calmSeconds(4)}',
        isLiveRegion: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('vibração segue a escolha', (tester) async {
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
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
    Future<int> phases(bool on) async {
      await tester.pumpWidget(const SizedBox());
      await pump(tester, stored: {calmSettingsKey: '{"haptics":$on}'});
      await tap(tester, l10n.calmStart);
      haptics.clear();
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 6));
      return haptics.length;
    }

    expect(await phases(true), 2);
    expect(await phases(false), 0);
  });

  testWidgets('ajustes: alfinete, duração e registro desligado', (
    tester,
  ) async {
    final prefs = await pump(tester);
    await tap(tester, l10n.calmOptions);
    await tester.tap(find.byTooltip('${l10n.calmPin}: ${l10n.calmTechBox}'));
    await tap(tester, l10n.calmMinutes(5));
    await tap(tester, l10n.calmOptionsRecord);
    final saved = CalmRepository(prefs).readSettings();
    expect(
      (saved.first, saved.minutes, saved.record),
      (CalmTechnique.box, 5, false),
    );
    await tap(tester, l10n.calmTechSigh);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text(l10n.calmPhaseTopUp), findsOneWidget);
    expect(sessions(prefs), isEmpty);
  });

  testWidgets('no fim, fixar a técnica troca a que abre primeiro', (
    tester,
  ) async {
    final prefs = await pump(tester);
    await tap(tester, l10n.calmOptions);
    await tap(tester, l10n.calmTechBox);
    await tap(tester, l10n.calmStop);
    await tap(tester, l10n.calmPin);
    expect(find.text(l10n.calmPinned), findsOneWidget);
    expect(CalmRepository(prefs).readSettings().first, CalmTechnique.box);
  });

  testWidgets('ajuda liga para 192 e 188', (tester) async {
    final launcher = _FakeLauncher(works: true);
    await pump(tester, launcher: launcher);
    await tap(tester, l10n.calmHelp);
    expect(find.text(l10n.calmHelpSignChest), findsOneWidget);
    await tap(tester, l10n.calmCallSamu);
    await tap(tester, l10n.calmCallCvv);
    expect(launcher.calls, ['192', '188']);
    expect(find.text(l10n.calmCallFailed('188')), findsNothing);
  }, variant: platforms);

  testWidgets('aparelho sem telefone diz o número e o que fazer', (
    tester,
  ) async {
    await pump(tester, launcher: _FakeLauncher(works: false));
    await tap(tester, l10n.calmHelp);
    await tap(tester, l10n.calmCallSamu);
    expect(find.text(l10n.calmCallFailed('192')), findsOneWidget);
  });

  testWidgets('em outro idioma, os números aparecem como do Brasil', (
    tester,
  ) async {
    for (final code in ['en', 'es', 'ja']) {
      final other = lookupAppLocalizations(Locale(code));
      expect(other.calmCallSamu, contains(RegExp('Bra[sz]il|ブラジル')));
      expect(other.calmCallCvv, contains(RegExp('Bra[sz]il|ブラジル')));
    }
    final en = lookupAppLocalizations(const Locale('en'));
    await pump(tester, locale: const Locale('en'));
    await tap(tester, en.calmHelp);
    expect(find.text(en.calmHelpOutside), findsOneWidget);
  });

  testWidgets('Estímulo demais fecha a gaveta e abre o Acalmar agora', (
    tester,
  ) async {
    await pump(
      tester,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => UnstuckSheet.show(context),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tap(tester, 'abrir');
    expect(find.text(l10n.calmFromOverload), findsNothing);
    await tap(tester, UnstuckContext.overload.label(l10n));
    await tap(tester, l10n.calmFromOverload);
    await settle(tester);
    expect(find.byType(UnstuckSheet), findsNothing);
    expect(find.byType(CalmScreen), findsOneWidget);
  });

  testWidgets('a linha do Dia abre a tela', (tester) async {
    await pump(
      tester,
      home: const Scaffold(body: Center(child: CalmDayLine())),
    );
    await tap(tester, l10n.calmTitle);
    expect(find.byType(CalmScreen), findsOneWidget);
  });

  for (final code in ['pt', 'en', 'es', 'ja']) {
    testWidgets('$code cabe em 320x568 com texto 1.6', (tester) async {
      final words = lookupAppLocalizations(Locale(code));
      await pump(
        tester,
        size: const Size(320, 568),
        textScale: 1.6,
        locale: Locale(code),
        brightness: Brightness.dark,
        launcher: _FakeLauncher(works: false),
      );
      await tap(tester, words.calmHelp);
      await tap(tester, words.calmCallCvv);
      await tester.tapAt(const Offset(10, 10));
      await settle(tester);
      await tap(tester, words.calmOptions);
      await tap(tester, words.calmAboutTitle);
      await tester.tapAt(const Offset(10, 10));
      await settle(tester);
      for (final technique in CalmTechnique.values) {
        await tester.pumpWidget(const SizedBox());
        await pump(
          tester,
          stored: {calmSettingsKey: '{"first":"${technique.name}"}'},
          size: const Size(320, 568),
          textScale: 1.6,
          locale: Locale(code),
        );
        await tap(tester, words.calmStart);
        await tap(tester, words.calmStop);
        await tap(tester, words.calmWorse);
      }
    });
  }
}
