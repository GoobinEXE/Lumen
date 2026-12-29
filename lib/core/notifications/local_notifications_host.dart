import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../features/medications/service/reminder_schedule.dart';
import '../../features/tasks/domain/task_reminder_schedule.dart';
import '../../integrations/system/system_alarm.dart';
import 'reminder_notification_bus.dart';

typedef LocalNotificationHandler =
    Future<void> Function(
      NotificationResponse response, {
      required bool notifyUi,
    });

/// Init única do plugin — dose e tarefa compartilham categorias Darwin.
class LocalNotificationsHost {
  LocalNotificationsHost._();

  static final FlutterLocalNotificationsPlugin plugin =
      FlutterLocalNotificationsPlugin();

  static Future<void>? _initializing;
  static String? _localeCode;
  static AppLocalizations? _l10n;
  static DidReceiveBackgroundNotificationResponseCallback? _background;

  static LocalNotificationHandler? medicationHandler;
  static LocalNotificationHandler? taskHandler;

  static AppLocalizations? get l10n => _l10n;

  static void bindBackground(
    DidReceiveBackgroundNotificationResponseCallback callback,
  ) {
    _background = callback;
  }

  static Future<void> ensureInitialized(AppLocalizations l10n) {
    final code = l10n.localeName.split('_').first;
    if (_initializing != null && _localeCode == code) return _initializing!;
    _localeCode = code;
    _l10n = l10n;
    final future = _configure(l10n, code);
    _initializing = future;
    return future;
  }

  static Future<void> consumeLaunch() async {
    try {
      final details = await plugin.getNotificationAppLaunchDetails();
      if (details == null || !details.didNotificationLaunchApp) return;
      final response = details.notificationResponse;
      if (response == null) return;
      await dispatch(response, notifyUi: false);
    } catch (e) {
      debugPrint('[LocalNotifications] abertura: $e');
    }
  }

  /// Aplica os toques nos botões do alarme do sistema (Tomar / Concluir /
  /// Adiar) feitos com o Dart parado. Passa pelo mesmo caminho da ação da
  /// notificação.
  static Future<void> consumeSystemAlarmTaps({
    required bool notifyUi,
    SystemAlarm? systemAlarm,
  }) async {
    try {
      final taps = await (systemAlarm ?? SystemAlarm()).drainTaps();
      for (final tap in taps) {
        final response = systemAlarmTapResponse(tap);
        if (response != null) await dispatch(response, notifyUi: notifyUi);
      }
    } catch (e) {
      debugPrint('[LocalNotifications] alarme do sistema: $e');
    }
  }

  /// Traduz o toque no alarme para a ação equivalente da notificação.
  @visibleForTesting
  static NotificationResponse? systemAlarmTapResponse(SystemAlarmTap tap) {
    final kind = kindFromPayload(tap.payload);
    final stop = tap.action == SystemAlarmAction.stop;
    final String actionId;
    if (kind == medicationDoseKind || kind == medicationSnoozeKind) {
      // Remédio com confirmação: parar o alarme é "Vou tomar", não "Tomei".
      final confirm = ReminderPayload.decode(tap.payload)?.confirm ?? false;
      actionId = !stop
          ? medicationActionSnooze
          : (confirm ? medicationActionAcknowledge : medicationActionTaken);
    } else if (kind == taskReminderKind || kind == taskSnoozeKind) {
      actionId = stop ? taskActionComplete : taskActionSnooze;
    } else {
      return null;
    }
    return NotificationResponse(
      notificationResponseType:
          NotificationResponseType.selectedNotificationAction,
      actionId: actionId,
      payload: tap.payload,
      data: {_tappedAtKey: tap.at},
    );
  }

  static const _tappedAtKey = 'tappedAt';

  /// Hora do toque. O alarme do sistema guarda a dele até o app abrir; a ação
  /// da notificação chega na hora.
  static DateTime tappedAt(NotificationResponse response) {
    final at = response.data[_tappedAtKey];
    return at is DateTime ? at : DateTime.now();
  }

  static Future<void> dispatch(
    NotificationResponse response, {
    required bool notifyUi,
  }) async {
    final kind = kindFromPayload(response.payload);
    if (kind == appUpdateReminderKind) {
      if (response.notificationResponseType ==
          NotificationResponseType.selectedNotification) {
        final url = urlFromPayload(response.payload);
        if (url != null) ReminderNotificationBus.requestOpenAppUpdate(url);
      }
      return;
    }
    if (kind == appointmentReminderKind ||
        kind == checkInReminderKind ||
        kind == bedtimeReminderKind) {
      // Aviso sem botão: o toque só abre a aba.
      if (response.notificationResponseType ==
          NotificationResponseType.selectedNotification) {
        if (kind == appointmentReminderKind) {
          ReminderNotificationBus.requestOpenClinicalFolder();
        } else {
          ReminderNotificationBus.requestOpenCheckIn(
            closingDay: closingDayFromPayload(response.payload),
          );
        }
      }
      return;
    }
    if (kind == taskReminderKind || kind == taskSnoozeKind) {
      final handler = taskHandler;
      if (handler != null) await handler(response, notifyUi: notifyUi);
      return;
    }
    if (kind == medicationDoseKind ||
        kind == medicationSnoozeKind ||
        kind == medicationCheckKind) {
      final handler = medicationHandler;
      if (handler != null) await handler(response, notifyUi: notifyUi);
    }
  }

  /// Endereço da página de download no payload da versão nova.
  static String? urlFromPayload(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      final map = jsonDecode(payload);
      if (map is! Map) return null;
      final url = map['url'];
      return url is String && url.startsWith('https://') ? url : null;
    } catch (_) {
      return null;
    }
  }

  static String? kindFromPayload(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    try {
      final map = jsonDecode(payload);
      if (map is! Map) return null;
      return map['kind'] as String?;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _configure(
    AppLocalizations l10n,
    String languageCode,
  ) async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    final darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
      notificationCategories: [
        DarwinNotificationCategory(
          medicationDoseCategoryId(languageCode),
          actions: [
            DarwinNotificationAction.plain(
              medicationActionTaken,
              l10n.notificationActionTaken,
            ),
            DarwinNotificationAction.plain(
              medicationActionSnooze,
              l10n.notificationActionSnooze,
            ),
          ],
        ),
        DarwinNotificationCategory(
          medicationDoseConfirmCategoryId(languageCode),
          actions: [
            DarwinNotificationAction.plain(
              medicationActionAcknowledge,
              l10n.notificationActionWillTake,
            ),
            DarwinNotificationAction.plain(
              medicationActionSnooze,
              l10n.notificationActionSnooze,
            ),
          ],
        ),
        DarwinNotificationCategory(
          medicationCheckCategoryId(languageCode),
          actions: [
            DarwinNotificationAction.plain(
              medicationActionTaken,
              l10n.notificationActionTookIt,
            ),
            DarwinNotificationAction.plain(
              medicationActionNotYet,
              l10n.notificationActionNotYet,
            ),
          ],
        ),
        DarwinNotificationCategory(
          taskReminderCategoryId(languageCode),
          actions: [
            DarwinNotificationAction.plain(
              taskActionComplete,
              l10n.taskNotificationActionComplete,
            ),
            DarwinNotificationAction.plain(
              taskActionSnooze,
              l10n.taskNotificationActionSnooze,
            ),
          ],
        ),
      ],
    );

    try {
      await plugin.initialize(
        settings: InitializationSettings(
          android: android,
          iOS: darwin,
          macOS: darwin,
        ),
        onDidReceiveNotificationResponse: _onForeground,
        onDidReceiveBackgroundNotificationResponse: _background,
      );
    } catch (e) {
      debugPrint('[LocalNotifications] init: $e');
    }
  }

  static void _onForeground(NotificationResponse response) {
    // Agenda o Future; erros não derrubam o isolate de UI.
    dispatch(response, notifyUi: true).catchError((Object e) {
      debugPrint('[LocalNotifications] foreground: $e');
    });
  }
}
