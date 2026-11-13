import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/medications/domain/check_in_dose.dart';
import 'package:noa/features/medications/domain/medication_log.dart';

void main() {
  final now = DateTime(2026, 10, 31, 13, 30);

  MedicationLog dose(
    String id,
    int hour, {
    int minute = 0,
    bool taken = false,
    bool skipped = false,
    DateTime? snoozedUntil,
  }) {
    final scheduled = DateTime(2026, 10, 31, hour, minute);
    return MedicationLog(
      id: id,
      medicationId: 'm1',
      medicationName: 'Venvanse 30 mg',
      scheduledTime: scheduled,
      takenAt: taken ? scheduled : null,
      skipped: skipped,
      snoozedUntil: snoozedUntil,
    );
  }

  group('checkInDoseStatus', () {
    test('dose tomada hoje marca o chip e não sobra dose a marcar', () {
      final status = checkInDoseStatus([
        dose('a', 8, taken: true),
        dose('b', 13),
      ], now);

      expect(status.anyTaken, isTrue);
      expect(status.dueDose, isNull);
    });

    test('dose vencida pendente é a escolhida', () {
      final status = checkInDoseStatus([dose('a', 8)], now);

      expect(status.anyTaken, isFalse);
      expect(status.dueDose?.id, 'a');
    });

    test('dose que vence em 40 minutos entra; em 2 horas, não', () {
      expect(
        checkInDoseStatus([dose('a', 14, minute: 10)], now).dueDose?.id,
        'a',
      );
      expect(
        checkInDoseStatus([dose('b', 15, minute: 30)], now).dueDose,
        isNull,
      );
    });

    test('entre várias, vale a dose mais perto de agora', () {
      final status = checkInDoseStatus([
        dose('manha', 8),
        dose('tarde', 14),
      ], now);

      expect(status.dueDose?.id, 'tarde');
    });

    test('pulada e adiada ainda ativa ficam de fora', () {
      final status = checkInDoseStatus([
        dose('pulada', 8, skipped: true),
        dose('adiada', 13, snoozedUntil: now.add(const Duration(minutes: 10))),
      ], now);

      expect(status.dueDose, isNull);
    });

    test('adiada que já venceu volta a ser devida', () {
      final status = checkInDoseStatus([
        dose(
          'adiada',
          13,
          snoozedUntil: now.subtract(const Duration(minutes: 5)),
        ),
      ], now);

      expect(status.dueDose?.id, 'adiada');
    });

    test('sem log de hoje não há dose a marcar', () {
      final status = checkInDoseStatus(const [], now);

      expect(status.anyTaken, isFalse);
      expect(status.dueDose, isNull);
    });
  });
}
