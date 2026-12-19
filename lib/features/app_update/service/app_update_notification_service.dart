import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/notifications/local_notifications_host.dart';
import '../../../core/notifications/passive_reminder_scheduler.dart';
import '../../../core/notifications/reminder_level.dart';
import '../../../core/notifications/reminder_notification_bus.dart';
import '../domain/app_release.dart';
import '../domain/app_update_notifications.dart';

/// Notificação de versão nova do APK do site: uma na hora em que o Lumen
/// encontra a versão e lembretes alguns dias depois, cancelados quando a
/// pessoa atualiza, desliga o aviso ou toca em "Agora não". O toque abre a
/// página de download.
class AppUpdateNotificationService {
  AppUpdateNotificationService(this._prefs, {DateTime Function()? now})
    : _now = now ?? DateTime.now,
      _scheduler = PassiveReminderScheduler(
        _prefs,
        storageKey: 'noa_app_update_reminder_schedule_v1',
      );

  static const String notifiedKey = 'noa_app_update_notified_v1';
  static const String _quietChannel = 'app_update';

  final SharedPreferences _prefs;
  final DateTime Function() _now;
  final PassiveReminderScheduler _scheduler;
  Future<void> _queue = Future<void>.value();

  AppUpdateNotified? get notified {
    final raw = _prefs.getString(notifiedKey);
    if (raw == null) return null;
    try {
      return AppUpdateNotified.tryParse(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  /// [release] nulo quando não há versão a avisar.
  Future<void> sync(
    AppRelease? release, {
    required bool required,
    required AppLocalizations l10n,
  }) {
    final next = _queue.then((_) async {
      try {
        await _sync(release, required: required, l10n: l10n);
      } catch (e) {
        debugPrint('[AppUpdateNotification] sync: $e');
      }
    });
    _queue = next.then((_) {}, onError: (_, _) {});
    return next;
  }

  Future<void> _sync(
    AppRelease? release, {
    required bool required,
    required AppLocalizations l10n,
  }) async {
    final plan = planAppUpdateNotifications(
      offerBuild: release?.build,
      required: required,
      notified: notified,
      now: _now(),
    );
    if (release == null && plan.reminders.isEmpty && notified == null) {
      // Nunca houve aviso: não inicializa nada à toa.
      return;
    }
    await LocalNotificationsHost.ensureInitialized(l10n);
    final channels = PassiveReminderChannels(
      quietId: _quietChannel,
      alertId: _quietChannel,
      name: l10n.appUpdateChannelName,
      description: l10n.appUpdateChannelDesc,
    );
    final payload = release == null
        ? ''
        : jsonEncode({'kind': appUpdateReminderKind, 'url': release.pageUrl});

    if (plan.notifyNow && release != null) {
      await _requestPermission();
      await LocalNotificationsHost.plugin.show(
        id: passiveReminderId('appUpdate|now'),
        title: required
            ? l10n.appUpdateRequiredTitle(release.version)
            : l10n.appUpdateAvailableTitle(release.version),
        body: l10n.appUpdateNotificationBody,
        notificationDetails: _details(l10n),
        payload: payload,
      );
      await _prefs.setString(notifiedKey, jsonEncode(plan.notified!.toMap()));
    }

    await _scheduler.replace(
      reminders: [
        if (release != null)
          for (final when in plan.reminders)
            PassiveReminder(
              key: 'appUpdate|${release.build}|${when.toIso8601String()}',
              when: when,
              title: l10n.appUpdateReminderTitle(release.version),
              body: l10n.appUpdateNotificationBody,
              payload: payload,
              level: ReminderLevel.notification,
            ),
      ],
      channels: channels,
      locale: l10n.localeName,
    );
  }

  Future<void> _requestPermission() async {
    try {
      await LocalNotificationsHost.plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('[AppUpdateNotification] permissão: $e');
    }
  }

  NotificationDetails _details(AppLocalizations l10n) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _quietChannel,
        l10n.appUpdateChannelName,
        channelDescription: l10n.appUpdateChannelDesc,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        category: AndroidNotificationCategory.recommendation,
        icon: '@mipmap/ic_launcher',
      ),
    );
  }
}
