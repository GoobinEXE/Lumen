import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/notifications/local_notifications_host.dart';
import '../../../core/notifications/passive_reminder_scheduler.dart';
import '../../../core/notifications/reminder_notification_bus.dart';
import '../../../core/time/civil_day.dart';
import '../../../core/time/lumen_day.dart';
import '../domain/bedtime.dart';

/// Dias planejados de uma vez; o app replaneja ao abrir e ao voltar.
const bedtimeReminderDaysAhead = 3;

/// Aviso de início do preparo para dormir: o toque abre o Dia, onde fica a
/// lista da noite. Nenhum aviso depois da hora de dormir (D5).
class BedtimeReminderService {
  BedtimeReminderService(SharedPreferences prefs)
    : _scheduler = PassiveReminderScheduler(
        prefs,
        storageKey: 'noa_bedtime_reminder_schedule_v1',
      );

  final PassiveReminderScheduler _scheduler;
  Future<void> _queue = Future<void>.value();

  Future<void> sync(
    BedtimeSettings settings,
    AppLocalizations l10n, {
    String? sleepTime,
    LumenDayClock clock = const LumenDayClock(),
  }) {
    final next = _queue.then((_) async {
      try {
        await LocalNotificationsHost.ensureInitialized(l10n);
        await _scheduler.replace(
          reminders: planBedtimeReminders(
            settings,
            l10n,
            DateTime.now(),
            sleepTime: sleepTime,
            clock: clock,
          ),
          channels: PassiveReminderChannels(
            quietId: 'bedtime_reminders',
            alertId: 'bedtime_reminders_alert',
            name: l10n.bedtimeReminderChannelName,
            description: l10n.bedtimeReminderChannelDesc,
          ),
          locale: l10n.localeName,
        );
      } catch (e) {
        debugPrint('[BedtimeReminder] sync: $e');
      }
    });
    _queue = next.then((_) {}, onError: (_, _) {});
    return next;
  }
}

/// Avisos de início do preparo de hoje e dos próximos dias que ainda não
/// passaram. Sem hora de dormir no Perfil, nenhum.
@visibleForTesting
List<PassiveReminder> planBedtimeReminders(
  BedtimeSettings settings,
  AppLocalizations l10n,
  DateTime now, {
  String? sleepTime,
  LumenDayClock clock = const LumenDayClock(),
}) {
  if (!settings.enabled) return const [];
  final today = clock.dayOf(now);
  final result = <PassiveReminder>[];
  for (var offset = 0; offset < bedtimeReminderDaysAhead; offset++) {
    final day = DateTime(today.year, today.month, today.day + offset);
    final start = windDownStart(day, sleepTime, settings.leadMinutes);
    final bedtime = plannedBedtime(day, sleepTime);
    if (start == null || bedtime == null || !start.isAfter(now)) continue;
    result.add(
      PassiveReminder(
        key: 'bedtime|${civilDayKey(day)}',
        when: start,
        title: l10n.bedtimeReminderTitle,
        body: l10n.bedtimeReminderBody(settings.leadMinutes),
        payload: jsonEncode({'kind': bedtimeReminderKind}),
        level: settings.level,
      ),
    );
  }
  return result;
}
