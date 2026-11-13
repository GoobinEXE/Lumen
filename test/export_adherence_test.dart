import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/medications/domain/medication_log.dart';
import 'package:noa/features/routine_mood/domain/mood_entry.dart';
import 'package:noa/features/therapist_export/domain/export_adherence.dart';
import 'package:noa/features/therapist_export/domain/export_period.dart';
import 'package:noa/features/therapist_export/service/whatsapp_text_formatter.dart';
import 'package:noa/l10n/app_localizations.dart';

void main() {
  final now = DateTime(2026, 10, 31, 15);

  MedicationLog dose(
    String id,
    DateTime scheduled, {
    String medicationId = 'venvanse',
    String name = 'Venvanse 30 mg',
    DateTime? takenAt,
    bool skipped = false,
    DateTime? snoozedUntil,
  }) {
    return MedicationLog(
      id: id,
      medicationId: medicationId,
      medicationName: name,
      scheduledTime: scheduled,
      takenAt: takenAt,
      skipped: skipped,
      snoozedUntil: snoozedUntil,
    );
  }

  group('doseAdherenceForPeriod', () {
    test('conta tomada, pulada e sem registro por remédio', () {
      final logs = [
        dose(
          'a',
          DateTime(2026, 10, 29, 8),
          takenAt: DateTime(2026, 10, 29, 8, 5),
        ),
        dose('b', DateTime(2026, 10, 30, 8), skipped: true),
        dose('c', DateTime(2026, 10, 31, 8)),
      ];

      final result = doseAdherenceForPeriod(
        logs: logs,
        now: now,
        periodDays: 7,
      );

      expect(result, hasLength(1));
      expect(result.single.taken, 1);
      expect(result.single.skipped, 1);
      expect(result.single.unmarked, 1);
      expect(result.single.total, 3);
    });

    test('dose com horário depois de agora não entra na conta', () {
      final logs = [
        dose(
          'a',
          DateTime(2026, 10, 31, 8),
          takenAt: DateTime(2026, 10, 31, 8),
        ),
        dose('b', DateTime(2026, 10, 31, 20)),
      ];

      final result = doseAdherenceForPeriod(
        logs: logs,
        now: now,
        periodDays: 7,
      );

      expect(result.single.total, 1);
      expect(result.single.unmarked, 0);
    });

    test('adiada que já venceu conta como sem registro, não como pulada', () {
      final logs = [
        dose(
          'a',
          DateTime(2026, 10, 31, 8),
          snoozedUntil: DateTime(2026, 10, 31, 8, 15),
        ),
      ];

      final result = doseAdherenceForPeriod(
        logs: logs,
        now: now,
        periodDays: 7,
      );

      expect(result.single.unmarked, 1);
      expect(result.single.skipped, 0);
    });

    test('log antes do início do período fica de fora', () {
      final logs = [
        dose(
          'old',
          DateTime(2026, 10, 20, 8),
          takenAt: DateTime(2026, 10, 20, 8),
        ),
        dose(
          'new',
          DateTime(2026, 10, 30, 8),
          takenAt: DateTime(2026, 10, 30, 8),
        ),
      ];

      final week = doseAdherenceForPeriod(logs: logs, now: now, periodDays: 7);
      final month = doseAdherenceForPeriod(
        logs: logs,
        now: now,
        periodDays: 30,
      );

      expect(week.single.taken, 1);
      expect(month.single.taken, 2);
    });

    test('remédios diferentes ficam separados e em ordem de nome', () {
      final logs = [
        dose(
          'a',
          DateTime(2026, 10, 30, 8),
          takenAt: DateTime(2026, 10, 30, 8),
        ),
        dose(
          'b',
          DateTime(2026, 10, 30, 22),
          medicationId: 'melatonina',
          name: 'Melatonina 3 mg',
          skipped: true,
        ),
      ];

      final result = doseAdherenceForPeriod(
        logs: logs,
        now: now,
        periodDays: 7,
      );

      expect(result.map((d) => d.medicationName), [
        'Melatonina 3 mg',
        'Venvanse 30 mg',
      ]);
      expect(result.totalTaken, 1);
      expect(result.totalDoses, 2);
    });

    test('remédio renomeado aparece uma vez com o nome mais recente', () {
      final logs = [
        dose(
          'a',
          DateTime(2026, 10, 29, 8),
          name: 'Venvanse 20 mg',
          takenAt: DateTime(2026, 10, 29, 8),
        ),
        dose(
          'b',
          DateTime(2026, 10, 30, 8),
          takenAt: DateTime(2026, 10, 30, 8),
        ),
      ];

      final result = doseAdherenceForPeriod(
        logs: logs,
        now: now,
        periodDays: 7,
      );

      expect(result.single.medicationName, 'Venvanse 30 mg');
      expect(result.single.taken, 2);
    });

    test('sem log no período devolve lista vazia', () {
      expect(
        doseAdherenceForPeriod(logs: const [], now: now, periodDays: 7),
        isEmpty,
      );
    });
  });

  group('WhatsApp com adesão real', () {
    final l10n = lookupAppLocalizations(const Locale('pt'));
    final checkIn = MoodEntry(
      id: 'c-1',
      timestamp: DateTime.now(),
      valence: 3,
      energy: EnergyLevel.balanced,
      focus: FocusState.focused,
      tookMedication: true,
    );

    test('seção Doses entra e substitui a contagem do Check-in', () {
      final message = WhatsappTextFormatter.formatSummary(
        patientName: 'Teste',
        sleepRecords: const [],
        moodEntries: [checkIn],
        l10n: l10n,
        doseAdherence: const [
          DoseAdherence(
            medicationId: 'venvanse',
            medicationName: 'Venvanse 30 mg',
            taken: 5,
            skipped: 1,
            unmarked: 1,
          ),
        ],
      );

      expect(message, contains('*Doses*'));
      expect(
        message,
        contains(
          '- Venvanse 30 mg: 5 de 7 tomadas · 1 pulada · 1 sem registro',
        ),
      );
      expect(message, isNot(contains('Remédio tomado:')));
    });

    test('sem dose registrada, a seção some e a contagem do Check-in fica', () {
      final message = WhatsappTextFormatter.formatSummary(
        patientName: 'Teste',
        sleepRecords: const [],
        moodEntries: [checkIn],
        l10n: l10n,
      );

      expect(message, isNot(contains('*Doses*')));
      expect(message, contains('Remédio tomado:'));
    });

    test('linha omite puladas e sem registro quando são zero', () {
      final message = WhatsappTextFormatter.formatSummary(
        patientName: 'Teste',
        sleepRecords: const [],
        moodEntries: const [],
        l10n: l10n,
        doseAdherence: const [
          DoseAdherence(
            medicationId: 'm',
            medicationName: 'Melatonina 3 mg',
            taken: 1,
            skipped: 0,
            unmarked: 0,
          ),
        ],
      );

      expect(message, contains('- Melatonina 3 mg: 1 de 1 tomada\n'));
    });
  });

  group('recorte do período do export', () {
    test('datedInPeriod usa o mesmo início para 7 e 30 dias', () {
      final dates = [
        DateTime(2026, 10, 30),
        DateTime(2026, 10, 20),
        DateTime(2026, 9, 25),
      ];

      expect(datedInPeriod(dates, (d) => d, now: now, periodDays: 7), [
        DateTime(2026, 10, 30),
      ]);
      expect(datedInPeriod(dates, (d) => d, now: now, periodDays: 30), [
        DateTime(2026, 10, 30),
        DateTime(2026, 10, 20),
      ]);
    });

    test('Check-in sai no export sem a nota livre', () {
      final entry = MoodEntry(
        id: 'n-1',
        timestamp: now,
        valence: 2,
        energy: EnergyLevel.low,
        focus: FocusState.scattered,
        note: 'nota pessoal',
        emotionLabels: {'anxious'},
      );

      final exported = moodEntryForExport(entry);

      expect(exported.note, isNull);
      expect(exported.emotionLabels, {'anxious'});
      expect(exported.focus, FocusState.scattered);
    });
  });
}
