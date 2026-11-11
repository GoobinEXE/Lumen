import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/therapist_export/domain/care_contact.dart';

void main() {
  group('formatPhoneForDisplay', () {
    test('celular brasileiro salvo em dígitos ganha DDI, DDD e traço', () {
      expect(formatPhoneForDisplay('5511999990000'), '+55 11 99999-0000');
      expect(formatPhoneForDisplay('+5511999990000'), '+55 11 99999-0000');
    });

    test('fixo brasileiro de 8 dígitos também é separado', () {
      expect(formatPhoneForDisplay('551133334444'), '+55 11 3333-4444');
    });

    test('número que a pessoa já formatou fica como foi salvo', () {
      expect(formatPhoneForDisplay(' (11) 99999-0000 '), '(11) 99999-0000');
      expect(formatPhoneForDisplay('+55 11 99999-0000'), '+55 11 99999-0000');
    });

    test('número de outro país ou incompleto não é reescrito', () {
      expect(formatPhoneForDisplay('14155551234'), '14155551234');
      expect(formatPhoneForDisplay('5511'), '5511');
      expect(formatPhoneForDisplay(''), '');
    });
  });
}
