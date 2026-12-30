import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/medications/domain/continuous_use.dart';
import 'package:noa/features/medications/domain/efficacy_window.dart';
import 'package:noa/features/medications/domain/medication.dart';
import 'package:noa/features/medications/domain/medication_catalog.dart';
import 'package:noa/features/medications/domain/medication_log.dart';

void main() {
  group('matchCatalogByName', () {
    test('marca, genérico e acento caem no mesmo remédio', () {
      expect(matchCatalogByName('Venvanse')?.id, 'lisdexamfetamine');
      expect(
        matchCatalogByName('lisdexanfetamina 50mg')?.id,
        'lisdexamfetamine',
      );
      expect(matchCatalogByName('ATENTAH')?.id, 'atomoxetine');
      expect(matchCatalogByName('Melatonina')?.id, 'melatonin_ir');
    });

    test('o nome mais específico vence', () {
      expect(matchCatalogByName('Ritalina LA 20mg')?.id, 'methylphenidate_la');
      expect(matchCatalogByName('Ritalina')?.id, 'methylphenidate_ir');
      expect(matchCatalogByName('Circadin 2 mg')?.id, 'melatonin_pr');
    });

    test('outra liberação ou nome parecido nunca herda o horário errado', () {
      for (final name in [
        'Stilnox CR',
        'Zolpidem sublingual 5 mg',
        'Metilfenidato LP 54 mg',
        'Metilfenidato de liberação prolongada',
        'Melatonina de liberação prolongada',
        'Cloridrato de buprenorfina',
        'Concertar',
      ]) {
        expect(matchCatalogByName(name), isNull, reason: name);
      }
      expect(matchCatalogByName('Zolpidem liberação imediata')?.id, 'zolpidem');
    });

    test('nome fora do catálogo é remédio livre', () {
      expect(matchCatalogByName('Losartana'), isNull);
      expect(matchCatalogByName(''), isNull);
    });

    test('cada remédio do catálogo tem fonte e um único tipo de efeito', () {
      for (final entry in medicationCatalog) {
        expect(entry.source, isNotEmpty, reason: entry.id);
        expect(entry.effectModel, isNot(EffectModel.none), reason: entry.id);
        final dose = entry.doseProfile;
        if (dose == null) continue;
        for (final peak in dose.peaks) {
          final onset = dose.onset;
          if (onset != null) {
            expect(peak.start >= onset, isTrue, reason: entry.id);
          }
          final at = peak.at;
          if (at != null) {
            expect(at >= peak.start && at <= peak.end, isTrue);
          }
          final end = dose.duration;
          if (end != null) {
            expect(peak.end <= end, isTrue, reason: entry.id);
          }
        }
      }
    });
  });

  group('Medication e catálogo', () {
    Medication med(String name, {String? catalogId}) => Medication(
      id: 'm1',
      name: name,
      dosage: '30 mg',
      scheduledTimes: const ['08:00'],
      catalogId: catalogId,
    );

    test('remédio antigo sem o campo liga pelo nome', () {
      expect(med('Venvanse').effectModel, EffectModel.doseWindow);
      expect(med('Atentah').effectModel, EffectModel.continuous);
      expect(med('Losartana').effectModel, EffectModel.none);
    });

    test('livre escolhido pela pessoa não liga pelo nome', () {
      expect(med('Venvanse', catalogId: '').effectModel, EffectModel.none);
    });

    test('catalogId e grupo sobrevivem ao mapa', () {
      final saved = med(
        'Sono X',
        catalogId: '',
      ).copyWith(category: MedicationCategory.sleep);
      final read = Medication.fromMap(saved.toMap());
      expect(read.catalogId, '');
      expect(read.category, MedicationCategory.sleep);
      expect(Medication.fromMap(med('Venvanse').toMap()).catalogId, isNull);
    });

    test('duração diferente da bula conta como ajuste', () {
      final venvanse = med('Venvanse', catalogId: 'lisdexamfetamine');
      expect(venvanse.copyWith(durationHours: 14).durationAdjusted, isFalse);
      expect(venvanse.copyWith(durationHours: 10).durationAdjusted, isTrue);
    });

    test('duração que o app antigo preenchia não vira ajuste da pessoa', () {
      final old = med('Venvanse');
      for (final preset in [10, 12]) {
        final saved = old.copyWith(durationHours: preset);
        expect(saved.effectDurationHours, 14);
        expect(saved.durationAdjusted, isFalse);
      }
      expect(old.copyWith(durationHours: 8).effectDurationHours, 8);
      expect(med('Losartana').effectDurationHours, 10);
    });
  });

  group('EfficacyWindow.fromProfile', () {
    final taken = DateTime(2026, 11, 30, 8);

    test('Venvanse segue a fonte: começa 10h, pico 11–13, fim 22h', () {
      final w = EfficacyWindow.fromProfile(
        takenAt: taken,
        profile: catalogById('lisdexamfetamine')!.doseProfile!,
      );
      expect(w.onsetAt, DateTime(2026, 11, 30, 10));
      expect(w.peakStart, DateTime(2026, 11, 30, 11));
      expect(w.peakEnd, DateTime(2026, 11, 30, 13));
      expect(w.crashTime, DateTime(2026, 11, 30, 22));
      expect(w.phaseAt(DateTime(2026, 11, 30, 9)), EfficacyPhase.starting);
      expect(w.phaseAt(DateTime(2026, 11, 30, 10, 30)), EfficacyPhase.rising);
      expect(w.phaseAt(DateTime(2026, 11, 30, 12)), EfficacyPhase.peak);
      expect(w.phaseAt(DateTime(2026, 11, 30, 15)), EfficacyPhase.waning);
    });

    test('duração ajustada escala início e pico na mesma proporção', () {
      final w = EfficacyWindow.fromProfile(
        takenAt: taken,
        profile: catalogById('methylphenidate_oros')!.doseProfile!,
        durationHours: 6,
      );
      // Concerta: 12 h na bula, pico 6–10 h → metade.
      expect(w.peakStart, DateTime(2026, 11, 30, 11));
      expect(w.peakEnd, DateTime(2026, 11, 30, 13));
      expect(w.crashTime, DateTime(2026, 11, 30, 14));
    });

    test('Ritalina LA tem dois picos e o trecho entre eles', () {
      final w = EfficacyWindow.fromProfile(
        takenAt: taken,
        profile: catalogById('methylphenidate_la')!.doseProfile!,
      );
      expect(w.peaks, hasLength(2));
      expect(w.phaseAt(DateTime(2026, 11, 30, 10)), EfficacyPhase.peak);
      expect(w.phaseAt(DateTime(2026, 11, 30, 12)), EfficacyPhase.between);
      expect(
        w.nextPeakAfter(DateTime(2026, 11, 30, 12)),
        DateTime(2026, 11, 30, 12, 36),
      );
      expect(w.phaseAt(DateTime(2026, 11, 30, 13, 30)), EfficacyPhase.peak);
    });
  });

  group('continuousUseOf', () {
    final now = DateTime(2026, 11, 30, 20);
    MedicationLog log(int daysBack, {bool taken = true}) => MedicationLog(
      id: 'l$daysBack',
      medicationId: 'atx',
      medicationName: 'Atentah',
      scheduledTime: DateTime(2026, 11, 30 - daysBack, 8),
      takenAt: taken ? DateTime(2026, 11, 30 - daysBack, 8, 5) : null,
    );

    test('conta os dias tomados dos últimos 7 e a semana de uso', () {
      final use = continuousUseOf(
        medicationId: 'atx',
        logs: [log(0), log(1), log(3), log(4, taken: false), log(10)],
        now: now,
      );
      expect(use.daysTaken, 3);
      expect(use.lastDays, [false, false, false, true, false, true, true]);
      expect(use.weekOfUse, 2);
    });

    test('sem dose tomada, sem semana', () {
      final use = continuousUseOf(medicationId: 'atx', logs: [], now: now);
      expect(use.daysTaken, 0);
      expect(use.weekOfUse, isNull);
    });
  });

  group('Grupo 1 do catálogo', () {
    test('marcas comuns no Brasil caem no remédio certo', () {
      expect(matchCatalogByName('Rivotril 0,5mg')?.id, 'clonazepam');
      expect(matchCatalogByName('Stilnox')?.id, 'zolpidem');
      expect(matchCatalogByName('Lexapro')?.id, 'escitalopram');
      expect(matchCatalogByName('Zoloft')?.id, 'sertraline');
      expect(matchCatalogByName('Prozac')?.id, 'fluoxetine');
    });

    test('antidepressivos são contínuos; zolpidem tem instrução da bula', () {
      for (final id in ['escitalopram', 'sertraline', 'fluoxetine']) {
        expect(catalogById(id)!.effectModel, EffectModel.continuous);
      }
      expect(
        catalogById('fluoxetine')!.continuousProfile!.note,
        ContinuousNote.fullEffect4WeeksOrMore,
      );
      expect(
        catalogById('zolpidem')!.instruction,
        CatalogInstruction.rightBeforeBed,
      );
      expect(
        catalogById('melatonin_pr')!.instruction,
        CatalogInstruction.afterFoodBeforeBed,
      );
    });

    test('clonazepam não tem hora de fim: depois do pico fica em aberto', () {
      final entry = catalogById('clonazepam')!;
      expect(entry.defaultDurationHours, isNull);
      final taken = DateTime(2026, 11, 30, 8);
      final w = EfficacyWindow.fromProfile(
        takenAt: taken,
        profile: entry.doseProfile!,
        durationHours: 6,
      );
      expect(w.openEnded, isTrue);
      expect(w.phaseAt(DateTime(2026, 11, 30, 10)), EfficacyPhase.peak);
      expect(w.phaseAt(DateTime(2026, 11, 30, 18)), EfficacyPhase.waning);
      // A duração salva não encurta um efeito que a bula não limita.
      expect(w.phaseAt(DateTime(2026, 11, 30, 15)), isNot(EfficacyPhase.ended));
    });
  });
}
