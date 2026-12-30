import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/notifications/local_notifications_host.dart';
import 'package:noa/core/notifications/reminder_level.dart';
import 'package:noa/features/medications/data/medication_repository.dart';
import 'package:noa/features/medications/domain/medication.dart';
import 'package:noa/features/medications/domain/medication_log.dart';
import 'package:noa/features/medications/service/reminder_schedule.dart';
import 'package:noa/integrations/system/system_alarm.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// "Vou tomar" silencia o aviso sem marcar a dose; a dose só conta na
/// confirmação.
void main() {
  Map<String, dynamic> legacyMed() => {
    'id': 'm1',
    'name': 'Venvanse',
    'dosage': '30 mg',
    'scheduledTimes': ['08:00'],
  };

  group('Medication.confirmsDose', () {
    test('remédio salvo antes do campo segue o nível: ligado no Alarme', () {
      expect(Medication.fromMap(legacyMed()).confirmsDose, isTrue);
      final quiet = Medication.fromMap({
        ...legacyMed(),
        'reminderLevel': 'notification',
      });
      expect(quiet.confirmsDose, isFalse);
    });

    test('escolha da pessoa vence o nível e sobrevive ao mapa', () {
      final off = Medication.fromMap(legacyMed()).copyWith(confirmDose: false);
      expect(off.confirmsDose, isFalse);
      expect(Medication.fromMap(off.toMap()).confirmsDose, isFalse);

      final on = Medication.fromMap({
        ...legacyMed(),
        'reminderLevel': 'notification',
      }).copyWith(confirmDose: true);
      expect(Medication.fromMap(on.toMap()).confirmsDose, isTrue);
    });

    test('sem escolha, o mapa não grava a chave nova', () {
      expect(
        Medication.fromMap(legacyMed()).toMap().containsKey('confirmDose'),
        isFalse,
      );
    });
  });

  group('MedicationLog.acknowledgedAt', () {
    final scheduled = DateTime(2026, 11, 11, 8);

    test('ida e volta pelo mapa; dose antiga lê sem o campo', () {
      final log = MedicationLog(
        id: 'l1',
        medicationId: 'm1',
        medicationName: 'Venvanse 30 mg',
        scheduledTime: scheduled,
        acknowledgedAt: DateTime(2026, 11, 11, 8, 2),
      );
      final again = MedicationLog.fromMap(log.toMap());
      expect(again.acknowledgedAt, DateTime(2026, 11, 11, 8, 2));
      expect(again.awaitsConfirmation, isTrue);
      expect(again.isTaken, isFalse);

      final old = MedicationLog.fromMap({
        'id': 'l2',
        'medicationId': 'm1',
        'medicationName': 'Venvanse 30 mg',
        'scheduledTime': scheduled.toIso8601String(),
      });
      expect(old.acknowledgedAt, isNull);
      expect(old.awaitsConfirmation, isFalse);
    });

    test('dose tomada ou pulada não espera confirmação', () {
      final taken = MedicationLog(
        id: 'l1',
        medicationId: 'm1',
        medicationName: 'Venvanse',
        scheduledTime: scheduled,
        acknowledgedAt: scheduled,
        takenAt: scheduled,
      );
      expect(taken.awaitsConfirmation, isFalse);
    });
  });

  group('repositório', () {
    late SharedPreferences prefs;
    late MedicationRepository repo;
    final today = DateTime.now();
    final scheduled = DateTime(today.year, today.month, today.day, 8);

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        'noa_medications_list_v2': jsonEncode([
          {...legacyMed(), 'remainingStock': 10, 'totalStock': 30},
        ]),
        'noa_medication_logs_v2': jsonEncode([
          MedicationLog(
            id: 'l1',
            medicationId: 'm1',
            medicationName: 'Venvanse 30 mg',
            scheduledTime: scheduled,
          ).toMap(),
        ]),
      });
      prefs = await SharedPreferences.getInstance();
      repo = MedicationRepository(prefs);
    });

    test('Vou tomar guarda a hora e não desconta estoque', () async {
      final at = DateTime(today.year, today.month, today.day, 8, 3);
      await repo.acknowledgeLog('l1', at);

      final log = (await repo.logById('l1'))!;
      expect(log.acknowledgedAt, at);
      expect(log.isTaken, isFalse);
      expect((await repo.getMedications()).single.remainingStock, 10);
    });

    test('segundo Vou tomar mantém a primeira hora', () async {
      final first = DateTime(today.year, today.month, today.day, 8, 3);
      await repo.acknowledgeLog('l1', first);
      await repo.acknowledgeLog('l1', first.add(const Duration(minutes: 20)));
      expect((await repo.logById('l1'))!.acknowledgedAt, first);
    });

    test('confirmar marca a dose e encerra a espera', () async {
      await repo.acknowledgeLog('l1', scheduled);
      await repo.markAsTaken('l1', scheduled.add(const Duration(minutes: 12)));

      final log = (await repo.logById('l1'))!;
      expect(log.isTaken, isTrue);
      expect(log.awaitsConfirmation, isFalse);
      expect((await repo.getMedications()).single.remainingStock, 9);
    });

    test('dose já tomada não volta a esperar', () async {
      await repo.markAsTaken('l1', scheduled);
      await repo.acknowledgeLog('l1', scheduled);
      expect((await repo.logById('l1'))!.acknowledgedAt, isNull);
    });
  });

  group('ações do aviso', () {
    final dose = const ReminderPayload(
      kind: medicationDoseKind,
      medicationId: 'm1',
      name: 'Venvanse',
      time: '08:00',
      confirm: true,
    ).encode();

    test('Vou tomar, Tomei e Ainda não viram intenções', () {
      ReminderLaunchIntent intent(String action, String payload) =>
          reminderLaunchIntent(
            dismissed: false,
            selectedAction: true,
            actionId: action,
            payload: payload,
          );
      final check = const ReminderPayload(
        kind: medicationCheckKind,
        medicationId: 'm1',
        name: 'Venvanse',
        time: '08:00',
        logId: 'l1',
        confirm: true,
      ).encode();

      expect(
        intent(medicationActionAcknowledge, dose),
        ReminderLaunchIntent.acknowledge,
      );
      expect(intent(medicationActionTaken, check), ReminderLaunchIntent.taken);
      expect(
        intent(medicationActionNotYet, check),
        ReminderLaunchIntent.notYet,
      );
    });

    test('payload guarda a confirmação só quando ligada', () {
      expect(ReminderPayload.decode(dose)!.confirm, isTrue);
      final plain = const ReminderPayload(
        kind: medicationDoseKind,
        medicationId: 'm1',
        name: 'Venvanse',
        time: '08:00',
      ).encode();
      expect(plain.contains('confirm'), isFalse);
      expect(ReminderPayload.decode(plain)!.confirm, isFalse);
    });

    test(
      'parar o alarme do sistema de remédio com confirmação é Vou tomar',
      () {
        NotificationResponse? map(SystemAlarmAction action, String payload) =>
            LocalNotificationsHost.systemAlarmTapResponse(
              SystemAlarmTap(
                action: action,
                payload: payload,
                at: DateTime(2026),
              ),
            );
        expect(
          map(SystemAlarmAction.stop, dose)!.actionId,
          medicationActionAcknowledge,
        );
        expect(
          map(SystemAlarmAction.snooze, dose)!.actionId,
          medicationActionSnooze,
        );
      },
    );

    test('perguntas têm ids próprios por tentativa', () {
      final ids = {
        for (var i = 0; i < doseCheckDelaysMinutes.length; i++)
          doseCheckNotificationId('l1', i),
      };
      expect(ids.length, doseCheckDelaysMinutes.length);
      expect(ids.contains(snoozeNotificationId('l1')), isFalse);
      expect(doseCheckDelaysMinutes, [10, 20, 30]);
    });
  });

  test('nível Alarme ainda é o padrão do remédio novo', () {
    const med = Medication(
      id: 'm',
      name: 'X',
      dosage: '1',
      scheduledTimes: ['08:00'],
    );
    expect(med.reminderLevel, ReminderLevel.alarm);
    expect(med.confirmsDose, isTrue);
  });
}
