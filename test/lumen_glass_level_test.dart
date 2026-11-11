import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/theme/lumen_glass_level.dart';
import 'package:noa/core/theme/lumen_glass_style.dart';

void main() {
  test('resolveLumenGlassLevel: reduce transparency força solid', () {
    expect(
      resolveLumenGlassLevel(
        reduceTransparency: true,
        highContrast: true,
      ),
      LumenGlassLevel.solid,
    );
  });

  test('resolveLumenGlassLevel: high contrast vira tinted', () {
    expect(
      resolveLumenGlassLevel(
        reduceTransparency: false,
        highContrast: true,
      ),
      LumenGlassLevel.tinted,
    );
  });

  test('resolveLumenGlassLevel: padrão clear', () {
    expect(
      resolveLumenGlassLevel(
        reduceTransparency: false,
        highContrast: false,
      ),
      LumenGlassLevel.clear,
    );
  });

  test('preferência explícita ganha da acessibilidade', () {
    expect(
      resolveLumenGlassLevel(
        reduceTransparency: true,
        highContrast: true,
        preference: LumenGlassLevel.clear,
      ),
      LumenGlassLevel.clear,
    );
  });

  test('Sólido tira o vidro nativo mesmo no iOS 26+', () {
    expect(
      lumenNativeGlassEligible(
        iosMajorVersion: 26,
        level: LumenGlassLevel.solid,
      ),
      isFalse,
    );
  });

  testWidgets('tinted pede borda de contraste', (tester) async {
    expect(lumenGlassNeedsContrastBorder(LumenGlassLevel.tinted), isTrue);
    expect(lumenGlassNeedsContrastBorder(LumenGlassLevel.solid), isTrue);
    expect(lumenGlassNeedsContrastBorder(LumenGlassLevel.clear), isFalse);
  });
}
