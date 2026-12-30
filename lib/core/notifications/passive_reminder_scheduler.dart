import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import 'local_notification_scheduler.dart';
import 'local_notifications_host.dart';
import 'reminder_level.dart';

/// Um aviso sem botão (consulta, check-in) já com hora e texto.
class PassiveReminder {
  const PassiveReminder({
    required this.key,
    required this.when,
    required this.title,
    required this.body,
    required this.payload,
    required this.level,
  });

  /// Chave estável: o mesmo aviso mantém o mesmo id entre syncs.
  final String key;
  final DateTime when;
  final String title;
  final String body;
  final String payload;
  final ReminderLevel level;

  int get id => passiveReminderId(key);
}

/// Canal Android de um grupo de avisos, um para cada faixa de nível.
class PassiveReminderChannels {
  const PassiveReminderChannels({
    required this.quietId,
    required this.alertId,
    required this.name,
    required this.description,
  });

  /// Nível Notificação.
  final String quietId;

  /// Em destaque e Alarme: volume de alarme, importância máxima.
  final String alertId;
  final String name;
  final String description;
}

/// Agenda e troca um grupo inteiro de avisos sem botão.
///
/// Guarda os ids agendados em [storageKey] e só reagenda quando a lista
/// muda. A notificação usa o nível escolhido como o remédio: Em destaque
/// vira `timeSensitive` no iPhone; Alarme no Android toca até a resposta.
class PassiveReminderScheduler {
  PassiveReminderScheduler(this._prefs, {required this.storageKey});

  final SharedPreferences _prefs;
  final String storageKey;

  FlutterLocalNotificationsPlugin get _plugin => LocalNotificationsHost.plugin;

  static const _exactPromptedKey = 'noa_exact_alarm_prompted';

  /// Troca o grupo por [reminders]. [quietOnIos] tira o som do iPhone
  /// quando o alarme do sistema já toca no lugar da notificação.
  Future<void> replace({
    required List<PassiveReminder> reminders,
    required PassiveReminderChannels channels,
    required String locale,
    bool quietOnIos = false,
  }) async {
    try {
      await LocalNotificationScheduler.ensureTimeZone();
    } catch (e) {
      debugPrint('[PassiveReminder] fuso: $e');
      return;
    }
    final stored = _read();
    final mode = await _androidMode(prompt: reminders.isNotEmpty);
    final signature = _signature(reminders, mode, locale, quietOnIos);
    if (stored.signature == signature) return;

    if (reminders.isNotEmpty) await _requestPermissions();

    final next = reminders.map((r) => r.id).toSet();
    for (final id in stored.ids) {
      if (!next.contains(id)) await _plugin.cancel(id: id);
    }
    for (final reminder in reminders) {
      await LocalNotificationScheduler.zonedSchedule(
        id: reminder.id,
        title: reminder.title,
        body: reminder.body,
        when: tz.TZDateTime(
          tz.local,
          reminder.when.year,
          reminder.when.month,
          reminder.when.day,
          reminder.when.hour,
          reminder.when.minute,
        ),
        payload: reminder.payload,
        mode: mode,
        repeating: false,
        details: _details(channels, reminder.level, quietOnIos: quietOnIos),
      );
    }
    await _prefs.setString(
      storageKey,
      jsonEncode({'ids': next.toList(), 'signature': signature}),
    );
  }

  NotificationDetails _details(
    PassiveReminderChannels channels,
    ReminderLevel level, {
    required bool quietOnIos,
  }) {
    final insistent = level == ReminderLevel.alarm;
    final alarmLike = level.atLeastHighlighted;
    final silent = quietOnIos && insistent;
    final darwin = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: false,
      presentSound: !silent,
      presentBanner: true,
      presentList: true,
      interruptionLevel: silent
          ? InterruptionLevel.passive
          : alarmLike
          ? InterruptionLevel.timeSensitive
          : InterruptionLevel.active,
    );
    return NotificationDetails(
      android: AndroidNotificationDetails(
        alarmLike ? channels.alertId : channels.quietId,
        channels.name,
        channelDescription: channels.description,
        importance: alarmLike ? Importance.max : Importance.defaultImportance,
        priority: alarmLike ? Priority.high : Priority.defaultPriority,
        category: alarmLike
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.reminder,
        audioAttributesUsage: alarmLike
            ? AudioAttributesUsage.alarm
            : AudioAttributesUsage.notification,
        visibility: NotificationVisibility.private,
        fullScreenIntent: insistent,
        // FLAG_INSISTENT: o som repete até a pessoa responder.
        additionalFlags: insistent ? Int32List.fromList(const [4]) : null,
        icon: '@mipmap/ic_launcher',
      ),
      iOS: darwin,
      macOS: darwin,
    );
  }

  Future<AndroidScheduleMode> _androidMode({required bool prompt}) async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return AndroidScheduleMode.alarmClock;
    try {
      final exact = await android.canScheduleExactNotifications();
      if (exact == true) return AndroidScheduleMode.alarmClock;
      if (!prompt || (_prefs.getBool(_exactPromptedKey) ?? false)) {
        return AndroidScheduleMode.inexactAllowWhileIdle;
      }
      await _prefs.setBool(_exactPromptedKey, true);
      try {
        final granted = await android.requestExactAlarmsPermission();
        if (granted == true) return AndroidScheduleMode.alarmClock;
      } catch (e) {
        // O pedido não chegou a abrir: fica para a próxima vez. A marca é a
        // mesma do remédio.
        await _prefs.remove(_exactPromptedKey);
        debugPrint('[PassiveReminder] alarme exato: $e');
      }
      return AndroidScheduleMode.inexactAllowWhileIdle;
    } catch (e) {
      debugPrint('[PassiveReminder] alarme exato: $e');
      return AndroidScheduleMode.inexactAllowWhileIdle;
    }
  }

  Future<void> _requestPermissions() async {
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
    } catch (e) {
      debugPrint('[PassiveReminder] permissão: $e');
    }
  }

  String _signature(
    List<PassiveReminder> reminders,
    AndroidScheduleMode mode,
    String locale,
    bool quietOnIos,
  ) {
    final items =
        reminders
            .map(
              (r) =>
                  '${r.id}@${r.when.toIso8601String()}:${r.level.storageKey}:${r.title.hashCode}:${r.body.hashCode}',
            )
            .toList()
          ..sort();
    return '${mode.name}|$locale|$quietOnIos|${items.join(',')}';
  }

  ({List<int> ids, String signature}) _read() {
    final raw = _prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return (ids: const [], signature: '');
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return (ids: const [], signature: '');
      return (
        ids: [
          for (final id in map['ids'] as List<dynamic>? ?? const [])
            if (id is int) id,
        ],
        signature: map['signature'] as String? ?? '',
      );
    } catch (_) {
      return (ids: const [], signature: '');
    }
  }
}

/// Id estável (FNV-1a de 31 bits) a partir da chave do aviso.
int passiveReminderId(String key) {
  var hash = 0x811c9dc5;
  for (final unit in key.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return hash == 0 ? 1 : hash;
}
