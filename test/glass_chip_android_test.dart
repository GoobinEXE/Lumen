import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/theme/app_colors.dart';
import 'package:noa/core/widgets/glass_chip.dart';

void main() {
  Future<void> pump(WidgetTester tester, Brightness brightness) {
    return tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: brightness, useMaterial3: true),
        home: Scaffold(
          body: Wrap(
            children: [
              GlassChip(label: 'Ligado', selected: true, onTap: () {}),
              GlassChip(label: 'Desligado', onTap: () {}),
            ],
          ),
        ),
      ),
    );
  }

  for (final brightness in Brightness.values) {
    testWidgets('Android ($brightness): escolhido tem check, borda e fundo '
        'na cor do acento; desligado não', (tester) async {
      await pump(tester, brightness);

      final on = tester.widget<FilterChip>(
        find.widgetWithText(FilterChip, 'Ligado'),
      );
      final off = tester.widget<FilterChip>(
        find.widgetWithText(FilterChip, 'Desligado'),
      );

      expect(on.selected, isTrue);
      expect(on.side?.color, AppColors.primary);
      expect(off.side?.color, isNot(AppColors.primary));
      expect(on.selectedColor, isNot(off.backgroundColor));
      expect(
        find.descendant(
          of: find.widgetWithText(FilterChip, 'Ligado'),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.widgetWithText(FilterChip, 'Desligado'),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsNothing,
      );
    });
  }
}
