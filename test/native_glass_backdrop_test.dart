import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/theme/lumen_glass_level.dart';
import 'package:noa/core/theme/lumen_glass_style.dart';
import 'package:noa/core/widgets/glass_app_bar.dart';
import 'package:noa/core/widgets/glass_icon_button.dart';
import 'package:noa/core/widgets/glass_nav_bar.dart';
import 'package:noa/core/widgets/native_glass_backdrop.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('lumenNativeGlassEligible', () {
    test('iOS 26+ com Seguir sistema usa o vidro nativo', () {
      for (final level in [LumenGlassLevel.clear, LumenGlassLevel.tinted]) {
        expect(
          lumenNativeGlassEligible(
            iosMajorVersion: 26,
            followsSystem: true,
            level: level,
          ),
          isTrue,
        );
      }
      expect(
        lumenNativeGlassEligible(
          iosMajorVersion: 27,
          followsSystem: true,
          level: LumenGlassLevel.clear,
        ),
        isTrue,
      );
    });

    test('iOS 25 ou fora do iPhone fica no shader', () {
      for (final version in [null, 17, 25]) {
        expect(
          lumenNativeGlassEligible(
            iosMajorVersion: version,
            followsSystem: true,
            level: LumenGlassLevel.clear,
          ),
          isFalse,
        );
      }
    });

    test('escolha explícita no app ou Sólido não usa o nativo', () {
      expect(
        lumenNativeGlassEligible(
          iosMajorVersion: 27,
          followsSystem: false,
          level: LumenGlassLevel.tinted,
        ),
        isFalse,
      );
      expect(
        lumenNativeGlassEligible(
          iosMajorVersion: 27,
          followsSystem: true,
          level: LumenGlassLevel.solid,
        ),
        isFalse,
      );
    });

    test('host dos testes não é lido como iPhone', () {
      expect(lumenIosMajorVersion(), isNull);
    });
  });

  group('chrome iOS', () {
    final ios = TargetPlatformVariant.only(TargetPlatform.iOS);

    setUp(() {
      debugLumenForceFakeGlass = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform_views, (_) async {
        return null;
      });
    });

    tearDown(() {
      debugLumenIosMajorVersionOverride = null;
      debugLumenForceFakeGlass = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform_views, null);
    });

    Future<void> pumpChrome(
      WidgetTester tester, {
      required int iosMajor,
      LumenGlassLevel level = LumenGlassLevel.clear,
      bool followsSystem = true,
    }) async {
      debugLumenIosMajorVersionOverride = iosMajor;
      await tester.pumpWidget(
        MaterialApp(
          home: LumenGlassScope(
            level: level,
            reduceTransparency: level == LumenGlassLevel.solid,
            followsSystem: followsSystem,
            child: Scaffold(
              body: Column(
                children: [
                  GlassAppBar(
                    title: const Text('Perfil'),
                    actions: [
                      GlassIconButton(
                        tooltip: 'Configurações',
                        icon: Icons.settings,
                        onPressed: () {},
                      ),
                    ],
                  ),
                  const Spacer(),
                  GlassNavBar(
                    position: 0,
                    onSelected: (_) {},
                    destinations: const [
                      GlassNavDestination(
                        icon: Icons.home_outlined,
                        selectedIcon: Icons.home,
                        label: 'Início',
                      ),
                      GlassNavDestination(
                        icon: Icons.today_outlined,
                        selectedIcon: Icons.today,
                        label: 'Dia',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('iOS 27 com Seguir sistema pinta botão da app bar e dock nativos',
        (tester) async {
      await pumpChrome(tester, iosMajor: 27);
      expect(find.byType(NativeGlassBackdrop), findsNWidgets(2));
      expect(find.text('Início'), findsOneWidget);
    }, variant: ios);

    testWidgets('iOS 25 mantém o shader', (tester) async {
      await pumpChrome(tester, iosMajor: 25);
      expect(find.byType(NativeGlassBackdrop), findsNothing);
    }, variant: ios);

    testWidgets('Sólido mantém o caminho opaco', (tester) async {
      await pumpChrome(tester, iosMajor: 27, level: LumenGlassLevel.solid);
      expect(find.byType(NativeGlassBackdrop), findsNothing);
    }, variant: ios);

    testWidgets('Colorido escolhido no app mantém o shader', (tester) async {
      await pumpChrome(
        tester,
        iosMajor: 27,
        level: LumenGlassLevel.tinted,
        followsSystem: false,
      );
      expect(find.byType(NativeGlassBackdrop), findsNothing);
    }, variant: ios);
  });
}
