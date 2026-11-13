import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/features/calendar/presentation/day_digest_providers.dart';
import 'package:noa/features/profile/presentation/profile_photo.dart';
import 'package:noa/features/profile/presentation/profile_screen.dart';
import 'package:noa/features/profile/service/profile_photo_service.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SlowPicker implements PhotoPicker {
  /// O teste decide quando o seletor do sistema volta.
  final Completer<String?> answer = Completer<String?>();

  @override
  Future<String?> retrieveLost() async => null;

  @override
  Future<String?> pick(ProfilePhotoSource source) => answer.future;
}

class _NeverPicker implements PhotoPicker {
  int calls = 0;

  @override
  Future<String?> retrieveLost() async => null;

  @override
  Future<String?> pick(ProfilePhotoSource source) async {
    calls++;
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppLocalizations l10n;

  setUp(() async {
    await initializeDateFormatting('pt');
    l10n = lookupAppLocalizations(const Locale('pt'));
  });

  Future<(SharedPreferences, _NeverPicker)> pump(
    WidgetTester tester, {
    File? photo,
    bool introSeen = false,
  }) async {
    SharedPreferences.setMockInitialValues({
      'noa_onboarding_done_v1': true,
      if (introSeen) cameraIntroSeenKey: true,
    });
    final prefs = await SharedPreferences.getInstance();
    final picker = _NeverPicker();
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          activeLocaleProvider.overrideWithValue(const Locale('pt', 'BR')),
          markedHistoryDaysProvider.overrideWith((ref) async => <DateTime>{}),
          profilePhotoFileProvider.overrideWith((ref) async => photo),
          profilePhotoServiceProvider.overrideWithValue(
            ProfilePhotoService(
              picker: picker,
              documentsDir: () async => Directory.systemTemp,
            ),
          ),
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
    return (prefs, picker);
  }

  testWidgets('tocar no avatar abre a gaveta sem "Remover" quando não há '
      'foto', (tester) async {
    await pump(tester);
    await tester.tap(find.bySemanticsLabel(l10n.profilePhotoChange));
    await tester.pumpAndSettle();

    expect(find.text(l10n.profilePhotoTitle), findsOneWidget);
    expect(find.text(l10n.profilePhotoGallery), findsOneWidget);
    expect(find.text(l10n.profilePhotoCamera), findsOneWidget);
    expect(find.text(l10n.profilePhotoRemove), findsNothing);
  });

  testWidgets('com foto, a gaveta oferece remover', (tester) async {
    final file = File('${Directory.systemTemp.path}/lumen_sheet_test.jpg')
      ..writeAsBytesSync([0]);
    addTearDown(() => file.existsSync() ? file.deleteSync() : null);
    await pump(tester, photo: file);
    await tester.tap(find.bySemanticsLabel(l10n.profilePhotoChange));
    await tester.pumpAndSettle();

    expect(find.text(l10n.profilePhotoRemove), findsOneWidget);
  });

  testWidgets('câmera mostra o aviso do app só na primeira vez', (
    tester,
  ) async {
    final (prefs, picker) = await pump(tester);
    await tester.tap(find.bySemanticsLabel(l10n.profilePhotoChange));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.profilePhotoCamera));
    await tester.pumpAndSettle();

    expect(find.text(l10n.profilePhotoCameraIntroTitle), findsOneWidget);
    await tester.tap(find.text(l10n.profilePhotoNotNow));
    await tester.pumpAndSettle();
    expect(picker.calls, 0);
    expect(prefs.getBool(cameraIntroSeenKey), isNull);

    await tester.tap(find.text(l10n.profilePhotoCamera));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.profilePhotoCameraIntroContinue));
    await tester.pumpAndSettle();
    expect(picker.calls, 1);
    expect(prefs.getBool(cameraIntroSeenKey), isTrue);
  });

  testWidgets('aviso já visto vai direto para a câmera', (tester) async {
    final (_, picker) = await pump(tester, introSeen: true);
    await tester.tap(find.bySemanticsLabel(l10n.profilePhotoChange));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.profilePhotoCamera));
    await tester.pumpAndSettle();

    expect(find.text(l10n.profilePhotoCameraIntroTitle), findsNothing);
    expect(picker.calls, 1);
  });

  testWidgets('foto escolhida grava mesmo com a gaveta já fechada', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('lumen_sheet_slow');
    addTearDown(() => dir.deleteSync(recursive: true));
    final source = File('${dir.path}/picked.jpg')..writeAsBytesSync([9, 9]);
    final slow = _SlowPicker();
    SharedPreferences.setMockInitialValues({'noa_onboarding_done_v1': true});
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          activeLocaleProvider.overrideWithValue(const Locale('pt', 'BR')),
          markedHistoryDaysProvider.overrideWith((ref) async => <DateTime>{}),
          profilePhotoServiceProvider.overrideWithValue(
            ProfilePhotoService(
              picker: slow,
              documentsDir: () async => dir,
            ),
          ),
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
    await tester.tap(find.bySemanticsLabel(l10n.profilePhotoChange));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.profilePhotoGallery));
    await tester.pumpAndSettle();
    expect(find.text(l10n.profilePhotoTitle), findsNothing);

    // A gaveta já fechou e saiu da árvore; só agora o seletor responde.
    slow.answer.complete(source.path);
    // Cópia do arquivo é IO de verdade: alterna tempo real e quadros.
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
      if ((prefs.getString('noa_user_profile_v1') ?? '').contains('avatar_')) {
        break;
      }
    }
    await tester.pumpAndSettle();

    final saved = prefs.getString('noa_user_profile_v1');
    expect(saved, contains('avatar_'));
    expect(tester.takeException(), isNull);
  });
}
