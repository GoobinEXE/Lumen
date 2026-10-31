import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/theme/lumen_glass_level.dart';
import 'package:noa/core/widgets/native_glass_backdrop.dart';

void main() {
  test('vidro nativo fica desligado sem LUMEN_NATIVE_GLASS', () {
    expect(lumenNativeGlassSpike, isFalse);

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    for (final level in LumenGlassLevel.values) {
      expect(lumenUsesNativeGlass(level), isFalse);
    }
  });
}
