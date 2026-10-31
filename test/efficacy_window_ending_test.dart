import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/medications/domain/efficacy_window.dart';

void main() {
  final takenAt = DateTime(2026, 10, 31, 8);

  group('EfficacyWindow.isEnding', () {
    final window = EfficacyWindow.ofDose(takenAt: takenAt, durationHours: 10);

    test('ativo na última hora antes do fim cadastrado', () {
      expect(window.reboundNoticeStart, DateTime(2026, 10, 31, 17));
      expect(window.isEnding(DateTime(2026, 10, 31, 17)), isTrue);
      expect(window.isEnding(DateTime(2026, 10, 31, 17, 59)), isTrue);
    });

    test('inativo antes da última hora e depois do fim', () {
      expect(window.isEnding(DateTime(2026, 10, 31, 16, 59)), isFalse);
      expect(window.isEnding(DateTime(2026, 10, 31, 18)), isFalse);
      expect(window.isEnding(DateTime(2026, 10, 31, 19)), isFalse);
    });

    test('janela de 1 hora mostra o aviso desde a tomada', () {
      final short = EfficacyWindow.ofDose(takenAt: takenAt, durationHours: 1);

      expect(short.reboundNoticeStart, takenAt);
      expect(short.isEnding(takenAt), isTrue);
      expect(short.isEnding(takenAt.add(const Duration(minutes: 59))), isTrue);
    });
  });
}
