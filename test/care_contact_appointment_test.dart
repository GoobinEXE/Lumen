import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/therapist_export/domain/care_contact.dart';

void main() {
  final now = DateTime(2026, 10, 31, 10);

  CareContact contact(String id, {DateTime? appointment}) => CareContact(
    id: id,
    role: CareContactRole.psychiatrist,
    displayName: 'Dra. $id',
    phone: '5511999999999',
    updatedAt: DateTime(2026, 10, 1),
    nextAppointment: appointment,
  );

  group('CareContact.nextAppointment', () {
    test('data sobrevive a toMap e fromMap', () {
      final saved = contact('a', appointment: DateTime(2026, 11, 6, 14));
      final restored = CareContact.fromMap(saved.toMap());

      expect(restored.nextAppointment, DateTime(2026, 11, 6, 14));
    });

    test('contato sem data não grava a chave nova', () {
      final map = contact('a').toMap();

      expect(map.containsKey('nextAppointment'), isFalse);
      expect(CareContact.fromMap(map).nextAppointment, isNull);
    });

    test('JSON de antes do campo lê sem data', () {
      final restored = CareContact.fromMap({
        'id': 'old',
        'role': 'therapist',
        'displayName': 'Dra. Ana',
        'phone': '5511888888888',
        'updatedAt': '2026-10-06T09:00:00.000',
      });

      expect(restored.nextAppointment, isNull);
      expect(restored.displayName, 'Dra. Ana');
    });

    test('clearNextAppointment tira a data', () {
      final saved = contact('a', appointment: DateTime(2026, 11, 6, 14));

      expect(
        saved.copyWith(clearNextAppointment: true).nextAppointment,
        isNull,
      );
    });
  });

  group('nearestUpcomingAppointment', () {
    test('escolhe a consulta futura mais próxima entre os contatos', () {
      final contacts = [
        contact('longe', appointment: DateTime(2026, 12, 1, 9)),
        contact('perto', appointment: DateTime(2026, 11, 3, 15)),
        contact('sem'),
      ];

      expect(nearestUpcomingAppointment(contacts, now)?.id, 'perto');
    });

    test('consulta que já passou não conta', () {
      final contacts = [
        contact('passou', appointment: DateTime(2026, 10, 30, 14)),
      ];

      expect(nearestUpcomingAppointment(contacts, now), isNull);
    });
  });

  group('contactsByNextAppointment', () {
    test('consultas marcadas vêm primeiro, da mais próxima; o resto mantém a '
        'ordem salva', () {
      final contacts = [
        contact('sem-1'),
        contact('longe', appointment: DateTime(2026, 12, 1, 9)),
        contact('passou', appointment: DateTime(2026, 10, 30, 14)),
        contact('perto', appointment: DateTime(2026, 11, 3, 15)),
        contact('sem-2'),
      ];

      expect(contactsByNextAppointment(contacts, now).map((c) => c.id), [
        'perto',
        'longe',
        'sem-1',
        'passou',
        'sem-2',
      ]);
    });
  });
}
