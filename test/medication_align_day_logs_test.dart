import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/time/lumen_day.dart';
import 'package:noa/features/medications/data/medication_repository.dart';
import 'package:noa/features/medications/domain/medication.dart';
import 'package:noa/features/medications/domain/medication_log.dart';
import 'package:noa/features/medications/service/reminder_schedule.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('alignDayLogs cria slots faltantes sem duplicar minuto', () {
    final day = DateTime(2026, 10, 8);
    final med = Medication(
      id: 'm1',
      name: 'Lis',
      dosage: '30mg',
      shapeIcon: 'capsule',
      scheduledTimes: const ['08:00', '08:00', '14:00'],
      daysOfWeek: const [1, 2, 3, 4, 5, 6, 7],
    );
    final existing = [
      MedicationLog(
        id: 'l1',
        medicationId: 'm1',
        medicationName: 'Lis 30mg',
        scheduledTime: DateTime(2026, 10, 8, 8),
        takenAt: DateTime(2026, 10, 8, 8, 5),
      ),
    ];
    final result = MedicationRepository.alignDayLogs(day, [med], existing);
    final minutes = result
        .map((l) => '${l.scheduledTime.hour}:${l.scheduledTime.minute}')
        .toSet();
    expect(minutes, {'8:0', '14:0'});
    expect(result.where((l) => l.id == 'l1').single.isTaken, isTrue);
  });

  group('horário de dormir movido depois de a dose ser resolvida', () {
    final day = DateTime(2026, 12, 28);
    const clock = LumenDayClock();

    Future<MedicationRepository> repoWith(
      String time,
      MedicationLog log,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final repo = MedicationRepository(await SharedPreferences.getInstance());
      await repo.reload();
      await repo.saveMedication(
        Medication(
          id: 'm',
          name: 'Melatonina',
          dosage: '3 mg',
          scheduledTimes: [time],
          bedtimeOffsetMinutes: 0,
        ),
      );
      await repo.addExternalLog(log);
      return repo;
    }

    MedicationLog taken(DateTime slot, DateTime at) => MedicationLog(
      id: 'l',
      medicationId: 'm',
      medicationName: 'Melatonina 3 mg',
      scheduledTime: slot,
      takenAt: at,
    );

    test('23:30 vira 00:15: a dose da noite continua tomada', () async {
      final repo = await repoWith(
        '00:15',
        taken(DateTime(2026, 12, 28, 23, 30), DateTime(2026, 12, 28, 21)),
      );
      for (var i = 0; i < 2; i++) {
        final night = await repo.getLogsForPersonDay(day, clock);
        expect(night.single.id, 'l');
        expect(night.single.isTaken, isTrue);
        expect(night.single.scheduledTime, DateTime(2026, 12, 29, 0, 15));
      }
    });

    test('00:15 vira 23:30: a dose de ontem não vale por hoje', () async {
      final repo = await repoWith(
        '23:30',
        taken(DateTime(2026, 12, 28, 0, 15), DateTime(2026, 12, 28, 0, 20)),
      );
      final night = await repo.getLogsForPersonDay(day, clock);
      expect(night.single.scheduledTime, DateTime(2026, 12, 28, 23, 30));
      expect(night.single.isTaken, isFalse);
    });

    test('isDoseSettled olha a noite, não o dia civil', () {
      final med = Medication(
        id: 'm',
        name: 'Melatonina',
        dosage: '3 mg',
        scheduledTimes: const ['00:30'],
        bedtimeOffsetMinutes: 0,
      );
      final logs = [
        taken(DateTime(2026, 12, 28, 23, 45), DateTime(2026, 12, 28, 22)),
      ];
      expect(
        isDoseSettled(
          medication: med,
          at: DateTime(2026, 12, 29, 0, 30),
          logs: logs,
        ),
        isTrue,
      );
      expect(
        isDoseSettled(
          medication: med,
          at: DateTime(2026, 12, 30, 0, 30),
          logs: logs,
        ),
        isFalse,
      );
      // Remédio de horário fixo: só a dose exata.
      expect(
        isDoseSettled(
          medication: med.copyWith(clearBedtimeOffset: true),
          at: DateTime(2026, 12, 29, 0, 30),
          logs: logs,
        ),
        isFalse,
      );
    });
  });
}
