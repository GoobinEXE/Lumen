import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/persistence/async_mutex.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/features/exit_checklist/data/exit_widget_repository.dart';
import 'package:noa/features/exit_checklist/domain/exit_checklist.dart';
import 'package:noa/features/exit_checklist/presentation/exit_checklist_card.dart';
import 'package:noa/features/exit_checklist/presentation/exit_widget_preview.dart';
import 'package:noa/integrations/system/exit_widget_bridge.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Gaveta "Widget da tela de início", aberta do "Cadê minhas coisas?".
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(ExitWidgetBridge.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final l10n = lookupAppLocalizations(const Locale('pt'));

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<SharedPreferences> pumpGrid(
    WidgetTester tester, {
    required String? platform,
    bool canPin = false,
    double textScale = 1,
    Size size = const Size(390, 844),
  }) async {
    PersistenceLocks.restartForTest();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => switch (call.method) {
        'status' when platform != null => {
          'platform': platform,
          'canPin': canPin,
        },
        'requestPin' => false,
        _ => null,
      },
    );
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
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
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: TextScaler.linear(textScale),
            ),
            child: child ?? const SizedBox.shrink(),
          ),
          home: const Scaffold(
            body: SingleChildScrollView(child: ExitChecklistGrid()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return prefs;
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.text(l10n.exitWidgetTitle));
    await tester.pumpAndSettle();
  }

  testWidgets('aparelho sem widget não mostra o atalho', (tester) async {
    await pumpGrid(tester, platform: null);
    expect(find.text(l10n.exitWidgetTitle), findsNothing);
  });

  testWidgets('iPhone: só os passos do iPhone e sem botão de adicionar', (
    tester,
  ) async {
    await pumpGrid(tester, platform: 'ios');
    await openSheet(tester);
    expect(find.byType(ExitWidgetPreview), findsOneWidget);
    expect(find.text(l10n.exitWidgetHowIos1), findsOneWidget);
    expect(find.text(l10n.exitWidgetHowAndroid1), findsNothing);
    expect(find.text(l10n.exitWidgetPin), findsNothing);
  });

  testWidgets('Android: botão de adicionar e aviso quando não abre', (
    tester,
  ) async {
    await pumpGrid(tester, platform: 'android', canPin: true);
    await openSheet(tester);
    expect(find.text(l10n.exitWidgetHowAndroid1), findsOneWidget);
    expect(find.text(l10n.exitWidgetHowIos1), findsNothing);
    await tester.ensureVisible(find.text(l10n.exitWidgetPin));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.exitWidgetPin));
    await tester.pumpAndSettle();
    expect(find.text(l10n.exitWidgetPinFailed), findsOneWidget);
  });

  testWidgets('esconder e arrastar gravam; o último item trava', (
    tester,
  ) async {
    final prefs = await pumpGrid(tester, platform: 'ios');
    final repo = ExitWidgetRepository(prefs);
    await openSheet(tester);

    await tester.ensureVisible(find.byType(Switch).last);
    await tester.pumpAndSettle();
    final handles = find.byIcon(Icons.drag_handle_rounded);
    final gesture = await tester.startGesture(tester.getCenter(handles.at(5)));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(const Offset(0, -10));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    final moved = repo.read().order;
    expect(moved.indexOf(ExitItem.glasses), lessThan(5));

    for (var i = 0; i < 5; i++) {
      final target = find.byType(Switch).at(i);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }
    expect(repo.read().visible, [moved.last]);
    expect(tester.widget<Switch>(find.byType(Switch).last).onChanged, isNull);
    expect(find.text(l10n.exitWidgetMinOne), findsOneWidget);
  });

  testWidgets('cabe em 320 px com texto grande', (tester) async {
    await pumpGrid(
      tester,
      platform: 'android',
      canPin: true,
      textScale: 2,
      size: const Size(320, 568),
    );
    await tester.ensureVisible(find.text(l10n.exitWidgetTitle));
    await openSheet(tester);
    expect(tester.takeException(), isNull);
  });
}
