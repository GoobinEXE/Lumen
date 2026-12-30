import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/medications/data/medication_repository.dart';
import 'package:noa/features/medications/domain/medication_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dose marcada por engano volta a pendente; a do app Saúde fica como está.
void main() {
  final scheduled = DateTime(2026, 11, 30, 8);

  Map<String, dynamic> med({int remaining = 29}) => {
    'id': 'm1',
    'name': 'Venvanse',
    'dosage': '30 mg',
    'scheduledTimes': ['08:00'],
    'totalStock': 30,
    'remainingStock': remaining,
  };

  Map<String, dynamic> log({
    String id = 'l1',
    DateTime? takenAt,
    bool skipped = false,
    MedicationLogSource source = MedicationLogSource.lumen,
  }) => MedicationLog(
    id: id,
    medicationId: 'm1',
    medicationName: 'Venvanse 30 mg',
    scheduledTime: scheduled,
    takenAt: takenAt,
    skipped: skipped,
    skipReason: skipped ? 'esqueci' : null,
    source: source,
    acknowledgedAt: takenAt,
  ).toMap();

  Future<MedicationRepository> repoWith(
    Map<String, dynamic> medMap,
    Map<String, dynamic> logMap,
  ) async {
    SharedPreferences.setMockInitialValues({
      'noa_medications_list_v2': jsonEncode([medMap]),
      'noa_medication_logs_v2': jsonEncode([logMap]),
    });
    final repo = MedicationRepository(await SharedPreferences.getInstance());
    await repo.reload();
    return repo;
  }

  group('MedicationLog.canUndo', () {
    test('tomada ou pulada no Lumen pode ser desfeita; pendente não', () {
      final base = MedicationLog(
        id: 'l1',
        medicationId: 'm1',
        medicationName: 'Venvanse',
        scheduledTime: scheduled,
      );
      expect(base.canUndo, isFalse);
      expect(base.copyWith(takenAt: scheduled).canUndo, isTrue);
      expect(base.copyWith(skipped: true).canUndo, isTrue);
    });

    test('dose vinda do app Saúde não pode ser desfeita', () {
      final health = MedicationLog(
        id: 'l1',
        medicationId: 'm1',
        medicationName: 'Venvanse',
        scheduledTime: scheduled,
        takenAt: scheduled,
        source: MedicationLogSource.appleHealth,
      );
      expect(health.canUndo, isFalse);
    });
  });

  group('MedicationRepository.undoDose', () {
    test(
      'tomada volta a pendente no mesmo horário e devolve 1 ao estoque',
      () async {
        final repo = await repoWith(med(), log(takenAt: scheduled));
        expect(await repo.undoDose('l1'), isTrue);

        final undone = (await repo.logById('l1'))!;
        expect(undone.isTaken, isFalse);
        expect(undone.skipped, isFalse);
        expect(undone.acknowledgedAt, isNull);
        expect(undone.scheduledTime, scheduled);
        expect((await repo.getMedications()).single.remainingStock, 30);
      },
    );

    test('estoque devolvido não passa do total', () async {
      final repo = await repoWith(med(remaining: 30), log(takenAt: scheduled));
      expect(await repo.undoDose('l1'), isTrue);
      expect((await repo.getMedications()).single.remainingStock, 30);
    });

    test('pulada volta a pendente sem mexer no estoque', () async {
      final repo = await repoWith(med(), log(skipped: true));
      expect(await repo.undoDose('l1'), isTrue);

      final undone = (await repo.logById('l1'))!;
      expect(undone.skipped, isFalse);
      expect(undone.skipReason, isNull);
      expect((await repo.getMedications()).single.remainingStock, 29);
    });

    test('dose do app Saúde e dose pendente ficam como estão', () async {
      final health = await repoWith(
        med(),
        log(takenAt: scheduled, source: MedicationLogSource.appleHealth),
      );
      expect(await health.undoDose('l1'), isFalse);
      expect((await health.logById('l1'))!.isTaken, isTrue);

      final pending = await repoWith(med(), log());
      expect(await pending.undoDose('l1'), isFalse);
      expect((await pending.getMedications()).single.remainingStock, 29);
    });
  });
}
