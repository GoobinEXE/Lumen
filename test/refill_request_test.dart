import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/therapist_export/domain/care_contact.dart';
import 'package:noa/l10n/app_localizations.dart';

void main() {
  CareContact contact(
    String id,
    CareContactRole role, {
    String phone = '55119',
  }) {
    return CareContact(
      id: id,
      role: role,
      displayName: id,
      phone: phone,
      updatedAt: DateTime(2026, 10, 1),
    );
  }

  group('refillRequestContacts', () {
    test('psiquiatra vem primeiro e contato sem telefone sai', () {
      final result = refillRequestContacts([
        contact('terapeuta', CareContactRole.therapist),
        contact('sem-telefone', CareContactRole.psychiatrist, phone: ' '),
        contact('psiquiatra', CareContactRole.psychiatrist),
      ]);

      expect(result.map((c) => c.id), ['psiquiatra', 'terapeuta']);
    });

    test('sem contato com telefone devolve lista vazia', () {
      expect(
        refillRequestContacts([contact('a', CareContactRole.other, phone: '')]),
        isEmpty,
      );
    });
  });

  group('refillRequestMessage', () {
    final l10n = lookupAppLocalizations(const Locale('pt'));

    test('diz quantas doses restam', () {
      expect(
        l10n.refillRequestMessage('Venvanse 30 mg', 3),
        'Olá. Estou ficando sem Venvanse 30 mg: restam 3 doses. '
        'Você pode me enviar uma nova receita?',
      );
      expect(
        l10n.refillRequestMessage('Venvanse 30 mg', 1),
        contains('resta 1 dose.'),
      );
    });

    test('estoque zerado vira pedido direto', () {
      expect(
        l10n.refillRequestMessage('Venvanse 30 mg', 0),
        'Olá. Estou sem Venvanse 30 mg. Você pode me enviar uma nova receita?',
      );
      expect(l10n.controlledRxRemainingAlert(0), 'Acabou o estoque.');
    });
  });
}
