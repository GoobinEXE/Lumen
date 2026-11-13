import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/features/settings/domain/app_version.dart';
import 'package:noa/features/settings/presentation/about_screen.dart';
import 'package:noa/features/settings/presentation/settings_screen.dart';
import 'package:noa/features/settings/presentation/terms_sheet.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppLocalizations l10n;

  setUp(() async {
    SharedPreferences.setMockInitialValues(const {
      'noa_onboarding_done_v1': true,
    });
    await initializeDateFormatting('pt');
    l10n = lookupAppLocalizations(const Locale('pt'));
  });

  Future<void> pump(WidgetTester tester, Widget home) async {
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
        child: MaterialApp(
          locale: const Locale('pt', 'BR'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(body: home),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Ajustes mostra Sobre o Lumen com a versão', (tester) async {
    await pump(tester, ListView(children: const [SettingsSections()]));
    final version = l10n.aboutVersion(AppVersion.name, AppVersion.build);

    await tester.scrollUntilVisible(
      find.text(l10n.settingsAboutTile),
      300,
      scrollable: find.byType(Scrollable),
    );
    expect(find.text(l10n.settingsAboutTile), findsOneWidget);
    expect(find.text(version), findsOneWidget);
  });

  testWidgets('Sobre mostra versão, aviso médico, termos e licenças', (
    tester,
  ) async {
    await pump(tester, const AboutSections());

    expect(
      find.text(l10n.aboutVersion(AppVersion.name, AppVersion.build)),
      findsOneWidget,
    );
    expect(find.text(l10n.aboutMedicalTitle), findsOneWidget);
    expect(find.text(l10n.aboutCrisisBody), findsOneWidget);

    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text(l10n.aboutLicensesTile),
      300,
      scrollable: scrollable,
    );
    expect(find.text(l10n.aboutTermsTile), findsOneWidget);
    expect(find.text(l10n.aboutLicensesTile), findsOneWidget);

    await tester.scrollUntilVisible(
      find.textContaining('Prism. Todos os direitos'),
      300,
      scrollable: scrollable,
    );
    expect(find.textContaining('© 2026'), findsOneWidget);
  });

  testWidgets('Termos de uso abrem numa gaveta com todas as seções', (
    tester,
  ) async {
    await pump(tester, const AboutSections());
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text(l10n.aboutTermsTile),
      300,
      scrollable: scrollable,
    );
    await tester.tap(find.text(l10n.aboutTermsTile));
    await tester.pumpAndSettle();

    expect(find.byType(TermsContent), findsOneWidget);
    expect(find.text(l10n.termsHealthTitle), findsOneWidget);
    expect(find.text(l10n.termsUpdated), findsOneWidget);
  });
}
