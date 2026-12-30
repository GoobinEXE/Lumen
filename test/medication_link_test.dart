import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/medications/domain/medication.dart';
import 'package:noa/features/medications/domain/medication_link.dart';

void main() {
  Medication med(String id, {String? concept, MedicationSource? source}) {
    return Medication(
      id: id,
      name: 'Remédio $id',
      dosage: '10 mg',
      scheduledTimes: const ['08:00'],
      appleConceptId: concept,
      rxNormCode: concept == null ? null : '123',
      source: source ?? MedicationSource.local,
    );
  }

  group('medicationUsingConcept', () {
    test('conceito livre não tem dono', () {
      final meds = [med('a', concept: 'c1')];
      expect(medicationUsingConcept(meds, 'c2'), isNull);
    });

    test('conceito usado por outro remédio devolve esse remédio', () {
      final meds = [med('a', concept: 'c1'), med('b')];
      expect(medicationUsingConcept(meds, 'c1', exceptId: 'b')?.id, 'a');
    });

    test('o próprio remédio não bloqueia o seu conceito', () {
      final meds = [med('a', concept: 'c1')];
      expect(medicationUsingConcept(meds, 'c1', exceptId: 'a'), isNull);
    });
  });

  group('vínculo no Medication', () {
    test('clearAppleLink limpa conceito e RxNorm', () {
      final linked = med('a', concept: 'c1', source: MedicationSource.linked);
      final cleared = linked.copyWith(
        clearAppleLink: true,
        source: sourceAfterLink(linked, linked: false),
      );

      expect(cleared.appleConceptId, isNull);
      expect(cleared.rxNormCode, isNull);
      expect(cleared.isLinkedToAppleHealth, isFalse);
      expect(cleared.source, MedicationSource.local);
    });

    test(
      'remédio local vinculado vira linked; importado continua appleHealth',
      () {
        expect(
          sourceAfterLink(med('a'), linked: true),
          MedicationSource.linked,
        );
        expect(
          sourceAfterLink(
            med('b', source: MedicationSource.appleHealth),
            linked: true,
          ),
          MedicationSource.appleHealth,
        );
      },
    );

    test('vínculo sobrevive a toMap e fromMap', () {
      final linked = med('a', concept: 'c1', source: MedicationSource.linked);
      final restored = Medication.fromMap(linked.toMap());

      expect(restored.appleConceptId, 'c1');
      expect(restored.rxNormCode, '123');
      expect(restored.source, MedicationSource.linked);
    });
  });

  test('forma do app Saúde vira o ícone do remédio', () {
    expect(shapeIconForHealthForm('tablet'), 'tablet');
    expect(shapeIconForHealthForm('HKMedicationGeneralFormDrops'), 'drop');
    expect(shapeIconForHealthForm('liquid'), 'liquid');
    expect(shapeIconForHealthForm('inhaler'), 'capsule');
    expect(shapeIconForHealthForm(null), 'capsule');
  });
}
