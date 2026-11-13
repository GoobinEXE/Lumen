import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/core/theme/app_colors.dart';
import 'package:noa/core/widgets/prism_signature.dart';
import 'package:noa/features/settings/presentation/settings_screen.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = lookupAppLocalizations(const Locale('pt'));

  Widget host(
    Widget child, {
    Brightness brightness = Brightness.light,
    TextScaler textScaler = TextScaler.noScaling,
  }) {
    return MaterialApp(
      locale: const Locale('pt', 'BR'),
      theme: ThemeData(brightness: brightness),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: Scaffold(body: Center(child: child)),
        ),
      ),
    );
  }

  testWidgets('assinatura mostra "from" + Prism e lê uma frase só', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(host(const PrismSignature()));

    expect(find.text(l10n.brandSignatureFrom), findsOneWidget);
    expect(find.text(l10n.brandSignatureName), findsOneWidget);
    expect(find.byType(PrismMonogramTile), findsOneWidget);
    expect(find.bySemanticsLabel(l10n.brandSignatureSemantics), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('wordmark troca para Marfim no tema escuro', (tester) async {
    await tester.pumpWidget(
      host(const PrismSignature(), brightness: Brightness.dark),
    );

    final name = tester.widget<Text>(find.text(l10n.brandSignatureName));
    expect(name.style?.color, AppColors.prismMarfim);
  });

  testWidgets(
    'ladrilho cresce com o texto até 40 px e nunca fica abaixo de 24',
    (tester) async {
      await tester.pumpWidget(host(const PrismSignature()));
      expect(
        tester.getSize(find.byType(PrismMonogramTile)),
        const Size(24, 24),
      );

      await tester.pumpWidget(
        host(const PrismSignature(), textScaler: const TextScaler.linear(1.5)),
      );
      expect(
        tester.getSize(find.byType(PrismMonogramTile)),
        const Size(36, 36),
      );

      await tester.pumpWidget(
        host(const PrismSignature(), textScaler: const TextScaler.linear(3)),
      );
      expect(
        tester.getSize(find.byType(PrismMonogramTile)),
        const Size(40, 40),
      );
    },
  );

  testWidgets('Configurações termina com a assinatura depois de Sobre', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(const {
      'noa_onboarding_done_v1': true,
    });
    await initializeDateFormatting('pt');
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
        ],
        child: host(
          Scaffold(body: ListView(children: const [SettingsSections()])),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byType(PrismSignature),
      300,
      scrollable: find.byType(Scrollable),
    );
    await tester.pumpAndSettle();

    final feedback = tester.getCenter(find.text(l10n.settingsFeedbackTile));
    final signature = tester.getCenter(find.byType(PrismSignature));
    expect(signature.dy, greaterThan(feedback.dy));
  });
}
