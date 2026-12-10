import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/notifications/local_notifications_host.dart';
import '../../../core/notifications/passive_reminder_scheduler.dart';
import '../../../core/notifications/reminder_level.dart';
import '../../../core/notifications/reminder_notification_bus.dart';
import '../../../integrations/system/system_alarm.dart';
import '../domain/appointment_schedule.dart';
import '../domain/care_contact.dart';
import '../presentation/care_contact_labels.dart';

/// Grupo dos alarmes do sistema (AlarmKit) de consulta.
const appointmentSystemAlarmGroup = 'appointment';

/// Quantas ocorrências de cada consulta ficam agendadas. O app replaneja
/// ao abrir, então duas bastam e cabem no limite de 64 avisos do iOS.
const _occurrencesAhead = 2;

/// Avisos de consulta: véspera e antecedência no dia, no nível escolhido.
class AppointmentReminderService {
  AppointmentReminderService(
    SharedPreferences prefs, {
    SystemAlarm? systemAlarm,
  }) : _systemAlarm = systemAlarm ?? SystemAlarm(),
       _scheduler = PassiveReminderScheduler(
         prefs,
         storageKey: 'noa_appointment_reminder_schedule_v1',
       );

  final SystemAlarm _systemAlarm;
  final PassiveReminderScheduler _scheduler;

  Future<void> _queue = Future<void>.value();

  Future<void> sync(List<CareContact> contacts, AppLocalizations l10n) {
    final next = _queue.then((_) => _sync(contacts, l10n));
    _queue = next.then((_) {}, onError: (_, _) {});
    return next;
  }

  Future<void> _sync(List<CareContact> contacts, AppLocalizations l10n) async {
    try {
      await LocalNotificationsHost.ensureInitialized(l10n);
      final now = DateTime.now();
      final planned = planAppointmentReminders(contacts, l10n, now);
      final wantsAlarm = planned.any((r) => r.level == ReminderLevel.alarm);
      var status = await _systemAlarm.status();
      if (wantsAlarm && status == SystemAlarmStatus.notDetermined) {
        status = await _systemAlarm.requestAuthorization();
      }
      final alarmOn = status == SystemAlarmStatus.authorized;
      await _scheduler.replace(
        reminders: planned,
        channels: PassiveReminderChannels(
          quietId: 'appointment_reminders',
          alertId: 'appointment_reminders_alarm',
          name: l10n.appointmentReminderChannelName,
          description: l10n.appointmentReminderChannelDesc,
        ),
        locale: l10n.localeName,
        quietOnIos: alarmOn,
      );
      await _systemAlarm.replace(
        group: appointmentSystemAlarmGroup,
        alarms: [
          if (alarmOn)
            for (final reminder in planned)
              if (reminder.level == ReminderLevel.alarm)
                SystemAlarmSpec(
                  ref: reminder.key,
                  title: reminder.title,
                  stopLabel: l10n.appointmentReminderStop,
                  snoozeLabel: l10n.taskNotificationActionSnooze,
                  snoozeMinutes: 5,
                  payload: reminder.payload,
                  at: reminder.when,
                ),
        ],
      );
    } catch (e) {
      debugPrint('[AppointmentReminder] sync: $e');
    }
  }
}

/// Avisos de todas as consultas marcadas, em ordem de hora.
@visibleForTesting
List<PassiveReminder> planAppointmentReminders(
  List<CareContact> contacts,
  AppLocalizations l10n,
  DateTime now,
) {
  final result = <PassiveReminder>[];
  for (final contact in contacts) {
    final anchor = contact.nextAppointment;
    if (anchor == null) continue;
    final reminder = contact.reminder;
    final name = careContactDisplayName(l10n, contact);
    for (final alert in appointmentAlerts(
      anchor: anchor,
      repeat: contact.appointmentRepeat,
      reminder: reminder,
      now: now,
      occurrences: _occurrencesAhead,
    )) {
      final time = careContactAppointmentTime(l10n, alert.appointment);
      final dayBefore = alert.kind == AppointmentAlertKind.dayBefore;
      result.add(
        PassiveReminder(
          key:
              'appt|${contact.id}|${alert.appointment.toIso8601String()}|${alert.kind.name}',
          when: alert.fireAt,
          title: dayBefore
              ? l10n.appointmentReminderTomorrowTitle(name)
              : l10n.appointmentReminderSoonTitle(name, time),
          body: dayBefore
              ? l10n.appointmentReminderTomorrowBody(time)
              : l10n.appointmentReminderSoonBody(
                  appointmentLeadLabel(l10n, reminder.minutesBefore),
                ),
          payload: jsonEncode({
            'kind': appointmentReminderKind,
            'contactId': contact.id,
            'at': alert.appointment.toIso8601String(),
          }),
          level: reminder.level,
        ),
      );
    }
  }
  result.sort((a, b) => a.when.compareTo(b.when));
  return result;
}
