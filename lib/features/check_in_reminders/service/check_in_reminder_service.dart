import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/notifications/local_notifications_host.dart';
import '../../../core/notifications/passive_reminder_scheduler.dart';
import '../../../core/notifications/reminder_notification_bus.dart';
import '../domain/check_in_reminder_settings.dart';

/// Dias planejados de uma vez. O app replaneja ao abrir; três dias com até
/// nove lembretes cabem no limite de 64 avisos do iOS junto com o resto.
const checkInReminderDaysAhead = 3;

/// Lembretes de check-in: o toque abre o Dia, onde fica a linha de humor.
class CheckInReminderService {
  CheckInReminderService(SharedPreferences prefs)
    : _scheduler = PassiveReminderScheduler(
        prefs,
        storageKey: 'noa_checkin_reminder_schedule_v1',
      );

  final PassiveReminderScheduler _scheduler;
  Future<void> _queue = Future<void>.value();

  Future<void> sync(
    CheckInReminderSettings settings,
    AppLocalizations l10n, {
    String? wakeTime,
    String? sleepTime,
  }) {
    final next = _queue.then(
      (_) => _sync(settings, l10n, wakeTime: wakeTime, sleepTime: sleepTime),
    );
    _queue = next.then((_) {}, onError: (_, _) {});
    return next;
  }

  Future<void> _sync(
    CheckInReminderSettings settings,
    AppLocalizations l10n, {
    String? wakeTime,
    String? sleepTime,
  }) async {
    try {
      await LocalNotificationsHost.ensureInitialized(l10n);
      await _scheduler.replace(
        reminders: planCheckInReminders(
          settings,
          l10n,
          DateTime.now(),
          wakeTime: wakeTime,
          sleepTime: sleepTime,
        ),
        channels: PassiveReminderChannels(
          quietId: 'checkin_reminders',
          alertId: 'checkin_reminders_alert',
          name: l10n.checkInReminderChannelName,
          description: l10n.checkInReminderChannelDesc,
        ),
        locale: l10n.localeName,
      );
    } catch (e) {
      debugPrint('[CheckInReminder] sync: $e');
    }
  }
}

/// Lembretes de hoje e dos próximos dias que ainda não passaram.
@visibleForTesting
List<PassiveReminder> planCheckInReminders(
  CheckInReminderSettings settings,
  AppLocalizations l10n,
  DateTime now, {
  String? wakeTime,
  String? sleepTime,
}) {
  if (!settings.enabled) return const [];
  final copies = [
    (l10n.checkInReminderTitle1, l10n.checkInReminderBody1),
    (l10n.checkInReminderTitle2, l10n.checkInReminderBody2),
    (l10n.checkInReminderTitle3, l10n.checkInReminderBody3),
  ];
  final result = <PassiveReminder>[];
  for (var offset = 0; offset < checkInReminderDaysAhead; offset++) {
    final day = DateTime(now.year, now.month, now.day + offset);
    final times = checkInReminderTimes(
      settings: settings,
      day: day,
      wakeTime: wakeTime,
      sleepTime: sleepTime,
    );
    for (var i = 0; i < times.length; i++) {
      final at = times[i];
      if (!at.isAfter(now)) continue;
      final copy = copies[(day.day + i) % copies.length];
      result.add(
        PassiveReminder(
          key: 'checkin|${at.toIso8601String()}',
          when: at,
          title: copy.$1,
          body: copy.$2,
          payload: jsonEncode({'kind': checkInReminderKind}),
          level: settings.level,
        ),
      );
    }
  }
  return result;
}
