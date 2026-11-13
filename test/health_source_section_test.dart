import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/features/health_sync/data/health_sync_prefs.dart';
import 'package:noa/features/health_sync/presentation/health_source_section.dart';
import 'package:noa/features/settings/presentation/settings_screen.dart';
import 'package:noa/integrations/health/health_app_source.dart';
import 'package:noa/integrations/health/health_service.dart';
import 'package:noa/integrations/health/health_source_preference.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Só o que a seção chama; o resto não deve ser usado.
class _FakeHealth implements HealthService {
  int permissionRequests = 0;
  int opens = 0;

  @override
  Future<bool> requestPermissions() async {
    permissionRequests++;
    return true;
  }

  @override
  Future<bool> openSamsungHealth() async {
    opens++;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppLocalizations l10n;
  late _FakeHealth health;

  setUp(() async {
    SharedPreferences.setMockInitialValues(const {
      'noa_onboarding_done_v1': true,
    });
    await initializeDateFormatting('pt');
    l10n = lookupAppLocalizations(const Locale('pt'));
    health = _FakeHealth();
  });

  Future<SharedPreferences> pump(
    WidgetTester tester,
    Widget child, {
    required HealthSourceStatus status,
    bool syncEnabled = false,
  }) async {
    if (syncEnabled) {
      SharedPreferences.setMockInitialValues({
        'noa_onboarding_done_v1': true,
        healthSyncEnabledKey: true,
      });
    }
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
          healthServiceProvider.overrideWithValue(health),
          healthSourceStatusProvider.overrideWith((ref) async => status),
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
          home: Scaffold(body: ListView(children: [child])),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return prefs;
  }

  const notAuthorized = HealthSourceStatus(
    active: HealthAppSource.healthConnect,
    offersChoice: true,
    samsungInstalled: true,
    samsungStatus: 'notAuthorized',
  );

  testWidgets('mostra as três fontes, a fonte lida agora e o motivo', (
    tester,
  ) async {
    await pump(
      tester,
      const HealthSourceSection(status: notAuthorized),
      status: notAuthorized,
    );

    expect(find.text(l10n.healthSourceAutomatic), findsOneWidget);
    expect(find.text(l10n.healthSourceSamsung), findsOneWidget);
    expect(find.text(l10n.healthSourceHealthConnect), findsOneWidget);
    expect(
      find.text(l10n.healthSourceActive(l10n.healthSourceHealthConnect)),
      findsOneWidget,
    );
    expect(find.text(l10n.healthSourceSamsungNotAuthorized), findsOneWidget);
    // Falta de liberação não se resolve abrindo o app.
    expect(find.text(l10n.healthSourceOpenSamsung), findsNothing);

    final automatic = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, l10n.healthSourceAutomatic),
    );
    expect(automatic.selected, isTrue);
  });

  testWidgets('escolher Health Connect grava a preferência e esconde o '
      'motivo do Samsung', (tester) async {
    final prefs = await pump(
      tester,
      const HealthSourceSection(status: notAuthorized),
      status: notAuthorized,
    );

    await tester.tap(find.text(l10n.healthSourceHealthConnect));
    await tester.pumpAndSettle();

    expect(
      prefs.getString(HealthSourcePreference.prefsKey),
      HealthSourcePreference.healthConnect.name,
    );
    expect(find.text(l10n.healthSourceSamsungNotAuthorized), findsNothing);
    // Sincronização desligada: nada de pedir permissão ainda.
    expect(health.permissionRequests, 0);
  });

  testWidgets('com a sincronização ligada, trocar de fonte já pede a '
      'permissão da fonte nova', (tester) async {
    await pump(
      tester,
      const HealthSourceSection(status: notAuthorized),
      status: notAuthorized,
      syncEnabled: true,
    );

    await tester.tap(find.text(l10n.healthSourceSamsung));
    await tester.pumpAndSettle();

    expect(health.permissionRequests, 1);

    // Tocar de novo na mesma fonte não pede de novo.
    await tester.tap(find.text(l10n.healthSourceSamsung));
    await tester.pumpAndSettle();
    expect(health.permissionRequests, 1);
  });

  testWidgets('Samsung Health desatualizado oferece abrir o app', (
    tester,
  ) async {
    const outdated = HealthSourceStatus(
      active: HealthAppSource.healthConnect,
      offersChoice: true,
      samsungInstalled: true,
      samsungStatus: 'oldVersion',
    );
    await pump(
      tester,
      const HealthSourceSection(status: outdated),
      status: outdated,
    );

    expect(find.text(l10n.healthSourceSamsungOldVersion), findsOneWidget);
    await tester.tap(find.text(l10n.healthSourceOpenSamsung));
    await tester.pump();
    expect(health.opens, 1);
  });

  testWidgets('Ajustes mostra a escolha só com Samsung Health instalado', (
    tester,
  ) async {
    await pump(
      tester,
      const SettingsSections(),
      status: const HealthSourceStatus(
        active: HealthAppSource.healthConnect,
        offersChoice: true,
        samsungInstalled: false,
      ),
    );
    expect(find.byType(HealthSourceSection), findsNothing);
  });

  testWidgets('Ajustes mostra a escolha no Android com Samsung Health', (
    tester,
  ) async {
    await pump(tester, const SettingsSections(), status: notAuthorized);
    await tester.scrollUntilVisible(
      find.byType(HealthSourceSection),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(HealthSourceSection), findsOneWidget);
  });

  testWidgets('iPhone não mostra a escolha', (tester) async {
    await pump(
      tester,
      const SettingsSections(),
      status: const HealthSourceStatus(
        active: HealthAppSource.appleHealthKit,
        offersChoice: false,
        samsungInstalled: false,
      ),
    );
    expect(find.byType(HealthSourceSection), findsNothing);
  });
}
