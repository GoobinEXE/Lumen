import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/medications/data/medication_repository.dart';
import 'package:noa/features/medications/domain/dose_event_merge.dart';
import 'package:noa/features/medications/domain/medication.dart';
import 'package:noa/features/medications/domain/medication_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final eight = DateTime(2026, 10, 30, 8);

  MedicationLog pending(String id, DateTime scheduled) => MedicationLog(
    id: id,
    medicationId: 'm1',
    medicationName: 'Venvanse 30 mg',
    scheduledTime: scheduled,
  );

  HealthDoseMerge merge(
    List<MedicationLog> existing,
    List<HealthDoseRecord> events,
  ) {
    return mergeHealthDoses(
      medicationId: 'm1',
      medicationName: 'Venvanse 30 mg',
      existing: existing,
      events: events,
    );
  }

  group('mergeHealthDoses', () {
    test('dose do Saúde no horário de uma pendente marca essa dose', () {
      final result = merge(
        [pending('local-8h', eight)],
        [
          HealthDoseRecord(
            status: 'taken',
            loggedAt: eight.add(const Duration(minutes: 5)),
            scheduledAt: eight,
          ),
        ],
      );

      expect(result.added, isEmpty);
      final log = result.updated.single;
      expect(log.id, 'local-8h');
      expect(log.takenAt, eight.add(const Duration(minutes: 5)));
      expect(log.source, MedicationLogSource.appleHealth);
    });

    test('dose marcada no Lumen não muda', () {
      final taken = pending('local-8h', eight).copyWith(takenAt: eight);
      final skipped = pending(
        'local-14h',
        DateTime(2026, 10, 30, 14),
      ).copyWith(skipped: true);

      final result = merge(
        [taken, skipped],
        [
          HealthDoseRecord(
            status: 'skipped',
            loggedAt: eight,
            scheduledAt: eight,
          ),
          HealthDoseRecord(
            status: 'taken',
            loggedAt: DateTime(2026, 10, 30, 14, 3),
            scheduledAt: DateTime(2026, 10, 30, 14),
          ),
        ],
      );

      expect(result.isEmpty, isTrue);
    });

    test('dose adiada no Lumen recebe o status do Saúde', () {
      final snoozed = pending(
        'local-8h',
        eight,
      ).copyWith(snoozedUntil: eight.add(const Duration(minutes: 15)));

      final result = merge(
        [snoozed],
        [
          HealthDoseRecord(
            status: 'skipped',
            loggedAt: eight,
            scheduledAt: eight,
          ),
        ],
      );

      final log = result.updated.single;
      expect(log.skipped, isTrue);
      expect(log.snoozedUntil, isNull);
    });

    test('sem log no horário, entra um log novo com id fixo', () {
      final first = merge(const [], [
        HealthDoseRecord(status: 'taken', loggedAt: eight, scheduledAt: eight),
      ]);
      final again = merge(first.added, [
        HealthDoseRecord(status: 'taken', loggedAt: eight, scheduledAt: eight),
      ]);

      expect(first.added.single.id, 'apple_${eight.millisecondsSinceEpoch}_m1');
      expect(again.isEmpty, isTrue);
    });

    test('dose avulsa usa o horário do registro', () {
      final avulsa = DateTime(2026, 10, 30, 16, 20);
      final result = merge(
        [pending('local-8h', eight)],
        [HealthDoseRecord(status: 'taken', loggedAt: avulsa)],
      );

      expect(result.updated, isEmpty);
      expect(result.added.single.scheduledTime, avulsa);
    });

    test('adiada, não interagida e desfeita no Saúde ficam de fora', () {
      final result = merge(
        [pending('local-8h', eight)],
        [
          HealthDoseRecord(
            status: 'snoozed',
            loggedAt: eight,
            scheduledAt: eight,
          ),
          HealthDoseRecord(
            status: 'unknown',
            loggedAt: eight,
            scheduledAt: eight,
          ),
        ],
      );

      expect(result.isEmpty, isTrue);
    });

    test('status mais recente do Saúde vence no mesmo horário', () {
      final result = merge(
        [pending('local-8h', eight)],
        [
          HealthDoseRecord(
            status: 'taken',
            loggedAt: eight.add(const Duration(minutes: 10)),
            scheduledAt: eight,
          ),
          HealthDoseRecord(
            status: 'skipped',
            loggedAt: eight,
            scheduledAt: eight,
          ),
        ],
      );

      expect(result.updated.single.isTaken, isTrue);
    });
  });

  group('MedicationRepository.applyHealthDoses', () {
    test(
      'desconta o estoque uma vez e não duplica na segunda leitura',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final repo = MedicationRepository(prefs);
        await repo.saveMedication(
          const Medication(
            id: 'm1',
            name: 'Venvanse',
            dosage: '30 mg',
            scheduledTimes: ['08:00'],
            totalStock: 30,
            remainingStock: 10,
          ),
        );
        await repo.addExternalLog(pending('local-8h', eight));
        final events = [
          HealthDoseRecord(
            status: 'taken',
            loggedAt: eight,
            scheduledAt: eight,
          ),
        ];

        await repo.applyHealthDoses(merge(await repo.getAllLogs(), events));
        await repo.applyHealthDoses(merge(await repo.getAllLogs(), events));

        final logs = await repo.getAllLogs();
        expect(logs, hasLength(1));
        expect(logs.single.isTaken, isTrue);
        final meds = await repo.getMedications();
        expect(meds.single.remainingStock, 9);
      },
    );
  });
}
