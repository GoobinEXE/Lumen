import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/features/app_update/data/app_update_repository.dart';
import 'package:noa/features/app_update/domain/app_release.dart';
import 'package:noa/features/app_update/presentation/app_update_banner.dart';
import 'package:noa/features/app_update/presentation/app_update_providers.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _json({
  int build = 22,
  int minSupported = 20,
  String app = 'dev.prism.lumen',
  String apkUrl = 'https://github.com/GoobinEXE/lumen-android/x.apk',
}) => {
  'schema': 1,
  'app': app,
  'version': '1.0.2',
  'build': build,
  'releasedAt': '2026-12-10',
  'minSupportedBuild': minSupported,
  'apkUrl': apkUrl,
  'sizeBytes': 70000000,
  'sha256': 'abc',
  'pageUrl': 'https://goobinexe.github.io/prism-site/lumen/android',
  'notes': {
    'pt': ['Item'],
    'en': ['Item EN'],
  },
};

void main() {
  group('AppRelease', () {
    test('lê o contrato do site e compara o build', () {
      final release = AppRelease.tryParse(_json())!;
      expect(release.version, '1.0.2');
      expect(release.notesFor('pt'), ['Item']);
      expect(release.notesFor('es'), ['Item EN']);
      expect(release.statusFor(22), AppUpdateStatus.upToDate);
      expect(release.statusFor(21), AppUpdateStatus.available);
      expect(release.statusFor(19), AppUpdateStatus.required);
    });

    test('recusa arquivo de outro app, sem https ou sem build', () {
      expect(AppRelease.tryParse(_json(app: 'com.outro')), isNull);
      expect(AppRelease.tryParse(_json(apkUrl: 'http://x/y.apk')), isNull);
      expect(AppRelease.tryParse(_json(build: 0)), isNull);
      expect(AppRelease.tryParse('lixo'), isNull);
    });

    test('ida e volta pelo cache mantém os campos', () {
      final release = AppRelease.tryParse(_json())!;
      final back = AppRelease.tryParse(release.toMap())!;
      expect(back.build, 22);
      expect(back.minSupportedBuild, 20);
      expect(back.releasedAt, DateTime(2026, 12, 10));
    });
  });

  group('AppUpdateRepository', () {
    late SharedPreferences prefs;
    late DateTime now;
    late int calls;
    late String? body;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      now = DateTime(2026, 12, 6, 10);
      calls = 0;
      body = jsonEncode(_json());
    });

    AppUpdateRepository repo() => AppUpdateRepository(
      prefs,
      now: () => now,
      fetch: (uri) async {
        calls++;
        expect(uri.queryParameters, isEmpty);
        return body;
      },
    );

    test('busca no máximo uma vez por dia e guarda a resposta', () async {
      final r = repo();
      expect((await r.latest())!.build, 22);
      now = now.add(const Duration(hours: 5));
      expect((await r.latest())!.build, 22);
      expect(calls, 1);

      now = now.add(const Duration(hours: 20));
      await r.latest();
      expect(calls, 2);
    });

    test('sem rede devolve o que já tinha', () async {
      final r = repo();
      await r.latest();
      body = null;
      expect((await r.latest(force: true))!.build, 22);
    });

    test('JSON quebrado não apaga o guardado', () async {
      final r = repo();
      await r.latest();
      body = '{quebrado';
      expect((await r.latest(force: true))!.build, 22);
    });

    test('desligado não vai à rede, salvo busca à mão', () async {
      final r = repo();
      await r.setEnabled(false);
      expect(await r.latest(), isNull);
      expect(calls, 0);
      expect((await r.latest(force: true))!.build, 22);
      expect(calls, 1);
    });
  });

  group('appUpdateOfferProvider', () {
    Future<ProviderContainer> container({
      required bool supported,
      int installed = 21,
      Map<String, Object> prefsValues = const {},
    }) async {
      SharedPreferences.setMockInitialValues(prefsValues);
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          appUpdateSupportedProvider.overrideWithValue(supported),
          installedBuildProvider.overrideWithValue(installed),
          appUpdateRepositoryProvider.overrideWithValue(
            AppUpdateRepository(prefs, fetch: (_) async => jsonEncode(_json())),
          ),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('fora do APK do site não oferece nada', () async {
      final c = await container(supported: false);
      expect(await c.read(appUpdateOfferProvider.future), isNull);
    });

    test('oferece a versão nova no APK do site', () async {
      final c = await container(supported: true);
      final offer = await c.read(appUpdateOfferProvider.future);
      expect(offer!.release.build, 22);
      expect(offer.required, isFalse);
    });

    test('"Agora não" esconde só aquela versão', () async {
      final c = await container(
        supported: true,
        prefsValues: {AppUpdateRepository.dismissedKey: 22},
      );
      expect(await c.read(appUpdateOfferProvider.future), isNull);
    });

    test('abaixo do mínimo suportado o aviso não some', () async {
      final c = await container(
        supported: true,
        installed: 19,
        prefsValues: {AppUpdateRepository.dismissedKey: 22},
      );
      final offer = await c.read(appUpdateOfferProvider.future);
      expect(offer!.required, isTrue);
    });
  });

  group('AppUpdateBanner', () {
    Future<void> pump(
      WidgetTester tester, {
      required bool supported,
      String? body,
    }) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            activeLocaleProvider.overrideWithValue(const Locale('pt', 'BR')),
            appUpdateSupportedProvider.overrideWithValue(supported),
            installedBuildProvider.overrideWithValue(21),
            appUpdateRepositoryProvider.overrideWithValue(
              AppUpdateRepository(prefs, fetch: (_) async => body),
            ),
          ],
          child: const MaterialApp(
            locale: Locale('pt', 'BR'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(body: AppUpdateBanner()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final l10n = lookupAppLocalizations(const Locale('pt'));

    testWidgets('mostra a versão nova e some com "Agora não"', (tester) async {
      await pump(tester, supported: true, body: jsonEncode(_json()));
      expect(find.text(l10n.appUpdateAvailableTitle('1.0.2')), findsOneWidget);

      await tester.tap(find.text(l10n.appUpdateLater));
      await tester.pumpAndSettle();
      expect(find.text(l10n.appUpdateAvailableTitle('1.0.2')), findsNothing);
    });

    testWidgets('sem rede ou fora do APK do site não desenha nada', (
      tester,
    ) async {
      await pump(tester, supported: true, body: null);
      expect(find.byType(FilledButton), findsNothing);

      await pump(tester, supported: false, body: jsonEncode(_json()));
      expect(find.byType(FilledButton), findsNothing);
    });
  });
}
