import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/notifications/local_notifications_host.dart';
import 'package:noa/core/notifications/reminder_level.dart';
import 'package:noa/features/medications/domain/medication.dart';
import 'package:noa/features/medications/service/reminder_schedule.dart';
import 'package:noa/features/tasks/domain/task_item.dart';
import 'package:noa/features/tasks/domain/task_reminder_schedule.dart';
import 'package:noa/integrations/system/system_alarm.dart';

void main() {
  group('ReminderLevel', () {
    test('lê os valores JSON antigos do estilo de aviso da tarefa', () {
      expect(
        ReminderLevel.fromStorage('notification'),
        ReminderLevel.notification,
      );
      expect(ReminderLevel.fromStorage('alarm'), ReminderLevel.highlighted);
      expect(ReminderLevel.fromStorage('insistent'), ReminderLevel.alarm);
      expect(ReminderLevel.fromStorage(null), ReminderLevel.notification);
      expect(
        ReminderLevel.fromStorage('???', fallback: ReminderLevel.alarm),
        ReminderLevel.alarm,
      );
    });

    test('tarefa salva grava o mesmo valor de antes', () {
      final task = TaskItem.fromMap({
        'id': 't1',
        'title': 'Pagar conta',
        'alertStyle': 'insistent',
      });
      expect(task.alertStyle, ReminderLevel.alarm);
      expect(task.toMap()['alertStyle'], 'insistent');
    });
  });

  group('Medication.reminderLevel', () {
    Map<String, dynamic> legacy() => {
      'id': 'm1',
      'name': 'Venvanse',
      'dosage': '30mg',
      'scheduledTimes': ['08:00'],
    };

    test('remédio salvo antes do campo vira Alarme', () {
      expect(Medication.fromMap(legacy()).reminderLevel, ReminderLevel.alarm);
    });

    test('ida e volta pelo mapa mantém o nível', () {
      final med = Medication.fromMap(
        legacy(),
      ).copyWith(reminderLevel: ReminderLevel.highlighted);
      final again = Medication.fromMap(med.toMap());
      expect(again.reminderLevel, ReminderLevel.highlighted);
    });
  });

  group('toque no alarme do sistema', () {
    final dose = const ReminderPayload(
      kind: medicationDoseKind,
      medicationId: 'm1',
      name: 'Venvanse',
      time: '08:00',
    ).encode();
    final task = const TaskReminderPayload(
      kind: taskReminderKind,
      taskId: 't1',
      title: 'Pagar conta',
      periodKey: '2026-10-30',
    ).encode();

    NotificationResponse? map(SystemAlarmAction action, String payload) {
      return LocalNotificationsHost.systemAlarmTapResponse(
        SystemAlarmTap(action: action, payload: payload, at: DateTime(2026)),
      );
    }

    test('Tomar e Adiar da dose viram as ações da notificação', () {
      final taken = map(SystemAlarmAction.stop, dose)!;
      expect(taken.actionId, medicationActionTaken);
      expect(
        taken.notificationResponseType,
        NotificationResponseType.selectedNotificationAction,
      );
      expect(
        map(SystemAlarmAction.snooze, dose)!.actionId,
        medicationActionSnooze,
      );
      expect(
        reminderLaunchIntent(
          dismissed: false,
          selectedAction: true,
          actionId: taken.actionId,
          payload: taken.payload,
        ),
        ReminderLaunchIntent.taken,
      );
    });

    test('Concluir e Adiar da tarefa viram as ações da notificação', () {
      expect(map(SystemAlarmAction.stop, task)!.actionId, taskActionComplete);
      expect(map(SystemAlarmAction.snooze, task)!.actionId, taskActionSnooze);
    });

    test('payload desconhecido é ignorado', () {
      expect(map(SystemAlarmAction.stop, '{"kind":"outro"}'), isNull);
    });
  });

  test('SystemAlarmSpec semanal manda hora, minuto e dias', () {
    const spec = SystemAlarmSpec(
      ref: 'm1|08:00',
      title: 'Hora do Venvanse',
      stopLabel: 'Tomar',
      snoozeLabel: 'Adiar',
      payload: '{}',
      hour: 8,
      minute: 0,
      weekdays: [1, 3, 5],
    );
    final map = spec.toMap();
    expect(map['hour'], 8);
    expect(map['weekdays'], [1, 3, 5]);
    expect(map.containsKey('atMs'), isFalse);
  });
}
