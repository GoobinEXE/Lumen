import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/features/health_sync/data/health_sync_prefs.dart';
import 'package:noa/features/health_sync/presentation/health_sync_consent_sheet.dart';
import 'package:noa/integrations/health/health_app_source.dart';
import 'package:noa/integrations/health/health_service.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Regressão do botão Conectar que girava sem fim: a gaveta sempre fecha,
/// com o resultado do pedido ou como recusa quando o SDK falha.
void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Future<List<bool?>> openSheet(
    WidgetTester tester,
    HealthService health,
  ) async {
    final results = <bool?>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          activeLocaleProvider.overrideWithValue(const Locale('pt', 'BR')),
          healthServiceProvider.overrideWithValue(health),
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
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    results.add(await HealthSyncConsentSheet.show(context));
                  },
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    return results;
  }

  Future<void> tapConnect(WidgetTester tester) async {
    final l10n = lookupAppLocalizations(const Locale('pt'));
    final connect = find.text(l10n.healthSyncConfirmButton);
    await tester.ensureVisible(connect);
    await tester.tap(connect);
    await tester.pumpAndSettle();
  }

  testWidgets('pedido aceito fecha a gaveta e liga a sincronização', (
    tester,
  ) async {
    final results = await openSheet(tester, _FakeHealth(granted: true));
    await tapConnect(tester);

    expect(results, [true]);
    expect(find.byType(HealthSyncConsentSheet), findsNothing);
    expect(prefs.getBool(healthSyncEnabledKey), isTrue);
  });

  testWidgets('erro do SDK fecha a gaveta como recusa, sem girar', (
    tester,
  ) async {
    final results = await openSheet(tester, _FakeHealth(throws: true));
    await tapConnect(tester);

    expect(results, [false]);
    expect(find.byType(HealthSyncConsentSheet), findsNothing);
    expect(prefs.getBool(healthSyncEnabledKey), isNot(true));
  });
}

class _FakeHealth implements HealthService {
  _FakeHealth({this.granted = false, this.throws = false});

  final bool granted;
  final bool throws;

  @override
  HealthAppSource get activeSource => HealthAppSource.appleHealthKit;

  @override
  bool get shouldGuideToHealthConnect => false;

  @override
  bool get samsungHealthInstalled => false;

  @override
  bool get offersSourceChoice => false;

  @override
  String? get samsungStatus => null;

  @override
  Future<bool> openSamsungHealth() async => false;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermissions() async {
    if (throws) throw PlatformException(code: 'auth', message: 'falhou');
    return granted;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
