import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/theme/glass_surface.dart';
import 'package:noa/core/theme/lumen_glass_level.dart';
import 'package:noa/core/theme/lumen_glass_style.dart';
import 'package:noa/core/widgets/glass_app_bar.dart';
import 'package:noa/core/widgets/glass_chip.dart';
import 'package:noa/core/widgets/glass_icon_button.dart';
import 'package:noa/core/widgets/glass_nav_bar.dart';
import 'package:noa/core/widgets/lumen_fab.dart';

final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);
final _android = TargetPlatformVariant.only(TargetPlatform.android);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('lumenNativeGlassEligible', () {
    test('iOS 26+ fora do Sólido usa o vidro nativo', () {
      for (final version in [26, 27]) {
        for (final level in [LumenGlassLevel.clear, LumenGlassLevel.tinted]) {
          expect(
            lumenNativeGlassEligible(iosMajorVersion: version, level: level),
            isTrue,
          );
        }
      }
    });

    test('iOS 25, fora do iPhone ou Sólido fica no desenho opaco', () {
      for (final version in [null, 17, 25]) {
        expect(
          lumenNativeGlassEligible(
            iosMajorVersion: version,
            level: LumenGlassLevel.clear,
          ),
          isFalse,
        );
      }
      expect(
        lumenNativeGlassEligible(
          iosMajorVersion: 27,
          level: LumenGlassLevel.solid,
        ),
        isFalse,
      );
    });

    test('host dos testes não é lido como iPhone', () {
      expect(lumenIosMajorVersion(), isNull);
    });
  });

  group('lumenNativeGlassEffectOf', () {
    test('só Transparente escolhido no app pede o vidro claro', () {
      expect(
        lumenNativeGlassEffectOf(
          level: LumenGlassLevel.clear,
          followsSystem: false,
        ),
        CNGlassEffect.clear,
      );
      expect(
        lumenNativeGlassEffectOf(
          level: LumenGlassLevel.clear,
          followsSystem: true,
        ),
        CNGlassEffect.regular,
      );
      expect(
        lumenNativeGlassEffectOf(
          level: LumenGlassLevel.tinted,
          followsSystem: false,
        ),
        CNGlassEffect.regular,
      );
    });
  });

  testWidgets('Android: gate Material, sem vidro nativo', (tester) async {
    expect(lumenUsesLiquidGlass(), isFalse);
    expect(lumenUsesMaterialChrome(), isTrue);
    expect(lumenNativeGlassAvailable(), isFalse);
  }, variant: _android);

  testWidgets('Android: GlassSurface monta Card e GlassChip, FilterChip',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              GlassSurface(child: Text('material')),
              GlassChip(label: 'chip', selected: true),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(Card), findsOneWidget);
    expect(find.byType(FilterChip), findsOneWidget);
    expect(find.byType(LiquidGlassContainer), findsNothing);
  }, variant: _android);

  testWidgets('sombra de surface tem blur 20', (tester) async {
    final shadows = lumenGlassShadow(isDark: true);
    expect(shadows.single.blurRadius, 20);
  }, variant: _ios);

  testWidgets('GlassSurface em Column scrollável não dispara Infinity/NaN',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                GlassSurface(
                  child: SizedBox(
                    width: double.infinity,
                    height: 120,
                    child: Text('contato'),
                  ),
                ),
                SizedBox(height: 800),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -200),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('contato'), findsOneWidget);
  }, variant: _ios);

  group('chrome iOS', () {
    setUp(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform_views, (_) async {
        return null;
      });
    });

    tearDown(() {
      debugLumenIosMajorVersionOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform_views, null);
    });

    Future<void> pumpChrome(
      WidgetTester tester, {
      required int iosMajor,
      LumenGlassLevel level = LumenGlassLevel.clear,
    }) async {
      debugLumenIosMajorVersionOverride = iosMajor;
      await tester.pumpWidget(
        MaterialApp(
          home: LumenGlassScope(
            level: level,
            reduceTransparency: level == LumenGlassLevel.solid,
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
                  const GlassSurface(child: Text('card')),
                  const GlassChip(label: 'chip'),
                  LumenFab(onPressed: () {}, icon: Icons.add, label: 'Novo'),
                  const Spacer(),
                  GlassNavBar(
                    position: 0,
                    onSelected: (_) {},
                    destinations: const [
                      GlassNavDestination(
                        icon: Icons.home_outlined,
                        selectedIcon: Icons.home,
                        label: 'Início',
                        symbol: 'clock',
                        selectedSymbol: 'clock.fill',
                      ),
                      GlassNavDestination(
                        icon: Icons.today_outlined,
                        selectedIcon: Icons.today,
                        label: 'Dia',
                        symbol: 'sun.max',
                        selectedSymbol: 'sun.max.fill',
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

    testWidgets(
        'iOS 27: barra de abas do sistema, botão e CTA em vidro nativo; '
        'card e chip opacos', (tester) async {
      await pumpChrome(tester, iosMajor: 27);
      expect(find.byType(CNTabBar), findsOneWidget);
      expect(find.byKey(GlassNavBar.lensKey), findsNothing);
      // Botão da app bar + FAB. Card e chip ficam fora do vidro.
      expect(find.byType(LiquidGlassContainer), findsNWidgets(2));
      expect(find.text('card'), findsOneWidget);
      expect(find.text('chip'), findsOneWidget);
      // Esvazia os timers internos do pacote (preparo das platform views).
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
    }, variant: _ios);

    testWidgets('iOS 25: cápsula opaca do Flutter, sem view nativa',
        (tester) async {
      await pumpChrome(tester, iosMajor: 25);
      expect(find.byType(CNTabBar), findsNothing);
      expect(find.byType(LiquidGlassContainer), findsNothing);
      expect(find.byKey(GlassNavBar.lensKey), findsOneWidget);
      expect(find.text('Início'), findsOneWidget);
    }, variant: _ios);

    testWidgets('Sólido no iOS 27 desliga o vidro nativo', (tester) async {
      await pumpChrome(tester, iosMajor: 27, level: LumenGlassLevel.solid);
      expect(find.byType(CNTabBar), findsNothing);
      expect(find.byType(LiquidGlassContainer), findsNothing);
      expect(find.byKey(GlassNavBar.lensKey), findsOneWidget);
    }, variant: _ios);
  });
}
