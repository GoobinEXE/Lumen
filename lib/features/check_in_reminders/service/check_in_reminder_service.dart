import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/notifications/local_notifications_host.dart';
import '../../../core/notifications/passive_reminder_scheduler.dart';
import '../../../core/notifications/reminder_notification_bus.dart';
import '../../../core/time/civil_day.dart';
import '../../../core/time/lumen_day.dart';
import '../domain/check_in_reminder_settings.dart';

/// Dias planejados de uma vez. O app replaneja ao abrir; três dias com até
/// nove lembretes cabem no limite de 64 avisos do iOS junto com o resto.
const checkInReminderDaysAhead = 3;

/// Quem fez um check-in há menos que isto não recebe o lembrete comum
/// seguinte (docs/FASE_3.md, D10).
const checkInReminderQuietAfterCheckIn = Duration(minutes: 90);

/// Lembretes de check-in: o toque abre o Dia, onde fica a linha de humor.
class CheckInReminderService {
  CheckInReminderService(SharedPreferences prefs)
    : _scheduler = PassiveReminderScheduler(
        prefs,
        storageKey: 'noa_checkin_reminder_schedule_v1',
      );

  final PassiveReminderScheduler _scheduler;
  Future<void> _queue = Future<void>.value();

  /// [closedDays]: dias do Lumen que já têm o check-in de fechamento; nenhum
  /// aviso desses dias fica agendado. [lastCheckIn]: hora do último check-in,
  /// que pula o lembrete comum logo depois dele.
  Future<void> sync(
    CheckInReminderSettings settings,
    AppLocalizations l10n, {
    String? wakeTime,
    String? sleepTime,
    LumenDayClock clock = const LumenDayClock(),
    Set<DateTime> closedDays = const {},
    DateTime? lastCheckIn,
  }) {
    final next = _queue.then(
      (_) => _sync(
        settings,
        l10n,
        wakeTime: wakeTime,
        sleepTime: sleepTime,
        clock: clock,
        closedDays: closedDays,
        lastCheckIn: lastCheckIn,
      ),
    );
    _queue = next.then((_) {}, onError: (_, _) {});
    return next;
  }

  Future<void> _sync(
    CheckInReminderSettings settings,
    AppLocalizations l10n, {
    String? wakeTime,
    String? sleepTime,
    required LumenDayClock clock,
    required Set<DateTime> closedDays,
    required DateTime? lastCheckIn,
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
          clock: clock,
          closedDays: closedDays,
          lastCheckIn: lastCheckIn,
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

/// Lembretes de hoje e dos próximos dias que ainda não passaram, mais o
/// fechamento de cada dia do Lumen.
///
/// No modo ao longo do dia, o fechamento noturno é o último aviso do dia:
/// horário fixo ou sorteado depois dele fica de fora. Dia já fechado
/// ([closedDays]) não recebe aviso nenhum. Nada é agendado depois da hora de
/// dormir, salvo o fechamento da manhã seguinte (docs/DIA_E_SONO.md, D5).
///
/// Lembrete comum a menos de [checkInReminderQuietAfterCheckIn] depois de
/// [lastCheckIn] fica de fora. O fechamento nunca é pulado por isso: ele
/// pergunta sobre o dia inteiro. Check-in no futuro (relógio do aparelho
/// mudado) não conta.
@visibleForTesting
List<PassiveReminder> planCheckInReminders(
  CheckInReminderSettings settings,
  AppLocalizations l10n,
  DateTime now, {
  String? wakeTime,
  String? sleepTime,
  LumenDayClock clock = const LumenDayClock(),
  Set<DateTime> closedDays = const {},
  DateTime? lastCheckIn,
}) {
  if (!settings.enabled) return const [];
  final quietUntil = lastCheckIn == null || lastCheckIn.isAfter(now)
      ? null
      : lastCheckIn.add(checkInReminderQuietAfterCheckIn);
  final copies = [
    (l10n.checkInReminderTitle1, l10n.checkInReminderBody1),
    (l10n.checkInReminderTitle2, l10n.checkInReminderBody2),
    (l10n.checkInReminderTitle3, l10n.checkInReminderBody3),
  ];
  final morning = closingIsNextMorning(settings);
  final closed = {for (final d in closedDays) civilDay(d)};
  final today = clock.dayOf(now);
  final result = <PassiveReminder>[];
  // Ontem entra pelo fechamento da manhã de hoje.
  for (var offset = -1; offset < checkInReminderDaysAhead; offset++) {
    final day = DateTime(today.year, today.month, today.day + offset);
    if (closed.contains(day)) continue;
    final closingAt = dayClosingReminderAt(
      settings: settings,
      day: day,
      wakeTime: wakeTime,
      sleepTime: sleepTime,
    );
    if (offset >= 0) {
      final times = checkInReminderTimes(
        settings: settings,
        day: day,
        wakeTime: wakeTime,
        sleepTime: sleepTime,
      );
      for (var i = 0; i < times.length; i++) {
        final at = times[i];
        if (!at.isAfter(now)) continue;
        if (quietUntil != null && at.isBefore(quietUntil)) continue;
        if (!morning && !at.isBefore(closingAt)) continue;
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
    if (!closingAt.isAfter(now)) continue;
    result.add(
      PassiveReminder(
        key: 'checkin-close|${civilDayKey(day)}',
        when: closingAt,
        title: morning
            ? l10n.dayClosingReminderMorningTitle
            : l10n.dayClosingReminderTitle,
        body: morning
            ? l10n.dayClosingReminderMorningBody
            : l10n.dayClosingReminderBody,
        payload: jsonEncode({
          'kind': checkInReminderKind,
          'closing': civilDayKey(day),
        }),
        level: settings.level,
      ),
    );
  }
  result.sort((a, b) => a.when.compareTo(b.when));
  return result;
}
