import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/localization/l10n_labels.dart';
import 'package:noa/features/routine_mood/domain/mood_entry.dart';
import 'package:noa/features/state_of_mind/domain/state_of_mind_entry.dart';
import 'package:noa/features/therapist_export/service/export_number_format.dart';
import 'package:noa/features/therapist_export/service/whatsapp_text_formatter.dart';
import 'package:noa/integrations/health/models/sleep_record.dart';
import 'package:noa/l10n/app_localizations.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('pt'));
  final en = lookupAppLocalizations(const Locale('en'));

  group('exportação sem dado de sono', () {
    test('o resumo diz que não há dado, sem média zero nem alerta de REM', () {
      final message = WhatsappTextFormatter.formatSummary(
        patientName: 'Teste',
        sleepRecords: const [],
        moodEntries: const [],
        l10n: l10n,
      );

      expect(message, contains('- Sem dados de sono no período'));
      expect(message, isNot(contains('REM')));
      expect(message, isNot(contains('Média:')));
    });

    test('com noite lida, a média usa a vírgula decimal do português', () {
      final message = WhatsappTextFormatter.formatSummary(
        patientName: 'Teste',
        sleepRecords: [
          SleepRecord(
            date: DateTime(2026, 11, 10),
            bedtime: DateTime(2026, 11, 9, 23, 30),
            wakeTime: DateTime(2026, 11, 10, 6),
            totalSleep: const Duration(hours: 6, minutes: 30),
            remSleep: const Duration(minutes: 90),
          ),
        ],
        moodEntries: const [],
        l10n: l10n,
      );

      expect(message, contains('- Média: *6,5h* por noite'));
      expect(message, contains('- REM médio: *1,5h* (dentro do esperado)'));
      expect(message, isNot(contains('Sem dados de sono')));
    });

    test('formatExportHours segue o separador do idioma', () {
      expect(formatExportHours(6.5, 'pt'), '6,5');
      expect(formatExportHours(6.5, 'en'), '6.5');
      expect(formatExportHours(7, 'pt'), '7,0');
    });
  });

  group('contagens no singular', () {
    test('um registro e uma vez não saem no plural', () {
      expect(l10n.weeklyCardReportsCount(1), '1 registro');
      expect(l10n.weeklyCardReportsCount(3), '3 registros');
      expect(l10n.waSensoryCount(1), '- Sobrecarga sensorial: *1 vez*');
      expect(l10n.waParalysisCount(1), '- Travado: *1 registro*');
      expect(l10n.patternsExportPeriod(1), 'Comparação do último dia');
      expect(l10n.patternsExportPeriod(30), 'Comparação dos últimos 30 dias');
      expect(l10n.weeklyCardNightsUnder6h(1), '1 noite < 6h');
      expect(en.weeklyCardReportsCount(1), '1 entry');
      expect(en.exportRoutineWater(1), 'Water: 1 glass');
    });
  });

  group('unidade do estoque pela forma do remédio', () {
    test('cápsula, comprimido e dose', () {
      expect(medicationUnitsLabel(l10n, 'capsule', 4), '4 cápsulas');
      expect(medicationUnitsLabel(l10n, 'tablet', 21), '21 comprimidos');
      expect(medicationUnitsLabel(l10n, 'tablet', 1), '1 comprimido');
      expect(medicationUnitsLabel(l10n, 'liquid', 10), '10 doses');
      expect(medicationUnitsLabel(l10n, 'drop', 1), '1 dose');
      expect(medicationUnitsLabel(l10n, null, 2), '2 cápsulas');
    });

    test('aviso de estoque concorda com a quantidade', () {
      expect(
        l10n.medsRxAlertRemaining(1, medicationUnitsLabel(l10n, 'tablet', 1)),
        'Resta 1 comprimido. Renove a receita.',
      );
      expect(
        l10n.medsRxAlertRemaining(4, medicationUnitsLabel(l10n, 'capsule', 4)),
        'Restam 4 cápsulas. Renove a receita.',
      );
      expect(
        l10n.medsRxAlertRemaining(0, medicationUnitsLabel(l10n, 'capsule', 0)),
        'Acabou o estoque. Renove a receita.',
      );
      expect(
        l10n.medsStockCount(21, medicationUnitsLabel(l10n, 'tablet', 30)),
        '21 de 30 comprimidos',
      );
    });
  });

  group('nome do humor', () {
    test('registro do Lumen usa a palavra do botão do Check-in', () {
      final entry = MoodEntry(
        id: 'm',
        timestamp: DateTime(2026, 11, 11, 9),
        valence: 4,
        energy: EnergyLevel.balanced,
        focus: FocusState.focused,
      );
      final som = StateOfMindEntry(
        kind: StateOfMindKind.momentary,
        valence: StateOfMindEntry.checkinScaleToValence(4),
        timestamp: DateTime(2026, 11, 11, 9),
      );

      expect(entry.valenceLabel(l10n), l10n.valenceGood);
      expect(som.valenceLabel(l10n), l10n.valenceGood);
      expect(checkInValenceLabel(l10n, 1), l10n.valenceVeryBad);
    });

    test('registro vindo do app Saúde mantém a escala de lá', () {
      final som = StateOfMindEntry(
        valence: 0.5,
        timestamp: DateTime(2026, 11, 11, 9),
        source: StateOfMindSource.appleHealth,
      );

      expect(som.valenceLabel(l10n), l10n.somValencePleasant);
    });
  });
}
