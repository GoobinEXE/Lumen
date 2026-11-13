import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/widgets/glass_chip.dart';

void main() {
  Future<double> width(WidgetTester tester, {required bool selected}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: Scaffold(
          body: Center(
            child: GlassChip(label: 'Quarta', selected: selected, onTap: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return tester.getSize(find.byType(GlassChip)).width;
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('$platform: escolher não muda a largura do chip', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      try {
        final off = await width(tester, selected: false);
        final on = await width(tester, selected: true);
        expect(on, moreOrLessEquals(off, epsilon: 0.5));
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }
}
