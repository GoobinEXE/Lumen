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

  group('normalizePickedPhone', () {
    test('celular da agenda sem DDI ganha +55', () {
      expect(
        normalizePickedPhone('(11) 99999-0000', defaultCallingCode: '55'),
        '+5511999990000',
      );
      expect(
        normalizePickedPhone('11 3333-4444', defaultCallingCode: '55'),
        '+551133334444',
      );
    });

    test('zero de discagem e código da operadora saem', () {
      expect(
        normalizePickedPhone('0 11 99999-0000', defaultCallingCode: '55'),
        '+5511999990000',
      );
      expect(
        normalizePickedPhone('0 21 11 99999-0000', defaultCallingCode: '55'),
        '+5511999990000',
      );
    });

    test('número já internacional fica com o país dele', () {
      expect(
        normalizePickedPhone('+55 (11) 99999-0000', defaultCallingCode: '55'),
        '+5511999990000',
      );
      expect(
        normalizePickedPhone('+1 415-555-0100', defaultCallingCode: '55'),
        '+14155550100',
      );
      expect(
        normalizePickedPhone('00 351 912 345 678', defaultCallingCode: '55'),
        '+351912345678',
      );
      expect(
        normalizePickedPhone('55 11 99999-0000', defaultCallingCode: '55'),
        '+5511999990000',
      );
    });

    test('sem país conhecido, ficam só os dígitos', () {
      expect(normalizePickedPhone('(11) 99999-0000'), '11999990000');
      expect(normalizePickedPhone('  '), '');
    });

    test('resultado sai formatado na leitura', () {
      final saved = normalizePickedPhone(
        '(11) 99999-0000',
        defaultCallingCode: '55',
      );
      expect(formatPhoneForDisplay(saved), '+55 11 99999-0000');
    });
  });

  group('callingCodeForRegion', () {
    test('país do aparelho decide; português sem país é Brasil', () {
      expect(callingCodeForRegion('BR', 'pt'), '55');
      expect(callingCodeForRegion('PT', 'pt'), '351');
      expect(callingCodeForRegion(null, 'pt'), '55');
      expect(callingCodeForRegion(null, 'en'), isNull);
      expect(callingCodeForRegion('ZZ', 'pt'), isNull);
    });
  });
}
