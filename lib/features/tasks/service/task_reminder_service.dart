import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/notifications/local_notification_scheduler.dart';
import '../../../core/notifications/local_notifications_host.dart';
import '../../../core/notifications/reminder_level.dart';
import '../../../integrations/system/system_alarm.dart';
import '../../medications/service/medication_reminder_service.dart'
    show localeFromSystem;
import '../data/task_quiet_hours_prefs.dart';
import '../data/task_repository.dart';
import '../domain/task_item.dart';
import '../domain/task_period.dart';
import '../domain/task_quiet_hours.dart';
import '../domain/task_reminder_schedule.dart';
import 'task_notification_bus.dart';

const _scheduleKey = 'noa_task_reminder_schedule_v1';
const _exactPromptedKey = 'noa_exact_alarm_prompted';

/// Grupo dos alarmes do sistema (AlarmKit) de tarefa.
const taskSystemAlarmGroup = 'task';

class TaskReminderService {
  TaskReminderService(this._prefs, {SystemAlarm? systemAlarm})
    : _systemAlarm = systemAlarm ?? SystemAlarm();

  final SharedPreferences _prefs;
  final SystemAlarm _systemAlarm;
  FlutterLocalNotificationsPlugin get _plugin => LocalNotificationsHost.plugin;

  Future<void> _queue = Future<void>.value();
  static bool _handlerBound = false;

  static Future<void> handleResponse(
    NotificationResponse response, {
    required bool notifyUi,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final l10n = lookupAppLocalizations(localeFromSystem());
      final service = TaskReminderService(prefs);
      await service.initialize(l10n);

      final intent = taskReminderLaunchIntent(
        dismissed:
            response.notificationResponseType ==
            NotificationResponseType.notificationDismissed,
        selectedAction:
            response.notificationResponseType ==
            NotificationResponseType.selectedNotificationAction,
        actionId: response.actionId,
        payload: response.payload,
      );
      if (intent == TaskReminderLaunchIntent.openRoutine) {
        TaskNotificationBus.requestOpenRoutine();
        return;
      }
      await service.applyResponse(response, l10n, notifyUi: notifyUi);
    } catch (e) {
      debugPrint('[TaskReminder] resposta: $e');
    }
  }

  static Future<void> handleBackgroundResponse(NotificationResponse response) {
    return handleResponse(response, notifyUi: false);
  }

  Future<void> initialize(AppLocalizations l10n) async {
    if (!_handlerBound) {
      LocalNotificationsHost.taskHandler = (response, {required notifyUi}) {
        return handleResponse(response, notifyUi: notifyUi);
      };
      _handlerBound = true;
    }
    await LocalNotificationsHost.ensureInitialized(l10n);
  }

  Future<void> syncIfNeeded(List<TaskItem> tasks, AppLocalizations l10n) {
    return _locked(() => _sync(tasks, l10n, force: false));
  }

  Future<void> syncAll(List<TaskItem> tasks, AppLocalizations l10n) {
    return _locked(() => _sync(tasks, l10n, force: true));
  }

  /// Estado real da permissão de notificação no aparelho (sem prompt).
  /// Android 13+: `areNotificationsEnabled`. iOS/macOS: `checkPermissions().isEnabled`.
  /// Plataforma sem resolver (ex. web/desktop não suportado) assume liberado.
  Future<bool> notificationsEnabled() async {
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        final enabled = await android.areNotificationsEnabled();
        return enabled ?? true;
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (ios != null) {
        final permissions = await ios.checkPermissions();
        return permissions?.isEnabled ?? true;
      }
      final macos = _plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >();
      if (macos != null) {
        final permissions = await macos.checkPermissions();
        return permissions?.isEnabled ?? true;
      }
      return true;
    } catch (e) {
      debugPrint('[TaskReminder] estado de notificação: $e');
      return true;
    }
  }

  /// Permissão de alarme exato no Android (sem prompt). Sempre `true` fora
  /// do Android, onde o conceito não existe.
  Future<bool> exactAlarmsAllowed() async {
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android == null) return true;
      final allowed = await android.canScheduleExactNotifications();
      return allowed ?? true;
    } catch (e) {
      debugPrint('[TaskReminder] estado de alarme exato: $e');
      return true;
    }
  }

  Future<void> applyResponse(
    NotificationResponse response,
    AppLocalizations l10n, {
    required bool notifyUi,
  }) async {
    final intent = taskReminderLaunchIntent(
      dismissed:
          response.notificationResponseType ==
          NotificationResponseType.notificationDismissed,
      selectedAction:
          response.notificationResponseType ==
          NotificationResponseType.selectedNotificationAction,
      actionId: response.actionId,
      payload: response.payload,
    );
    switch (intent) {
      case TaskReminderLaunchIntent.ignore:
        return;
      case TaskReminderLaunchIntent.openRoutine:
        if (notifyUi) TaskNotificationBus.requestOpenRoutine();
        return;
      case TaskReminderLaunchIntent.complete:
      case TaskReminderLaunchIntent.snooze:
        break;
    }

    final payload = TaskReminderPayload.decode(response.payload);
    if (payload == null) return;

    final repo = TaskRepository(_prefs);
    await repo.reload();
    // O toque no alarme do iPhone só chega aqui na próxima abertura do app;
    // vale a hora em que a pessoa tocou.
    final at = LocalNotificationsHost.tappedAt(response);

    if (intent == TaskReminderLaunchIntent.complete) {
      await repo.markComplete(payload.taskId, at);
      await _systemAlarm.cancelSnoozes(
        group: taskSystemAlarmGroup,
        ref: payload.taskId,
      );
    } else if (intent == TaskReminderLaunchIntent.snooze) {
      final task = await repo.getById(payload.taskId);
      final minutes = task?.naggingIntervalMinutes ?? payload.minutes ?? 5;
      await repo.snooze(
        payload.taskId,
        at.add(Duration(minutes: minutes < 1 ? 1 : minutes)),
      );
    }

    final tasks = await repo.getTasks();
    await syncAll(tasks, l10n);
    if (notifyUi) TaskNotificationBus.notifyTasksChanged();
  }

  Future<void> _sync(
    List<TaskItem> tasks,
    AppLocalizations l10n, {
    required bool force,
  }) async {
    await initialize(l10n);
    try {
      await _ensureTimeZone();
    } catch (e) {
      debugPrint('[TaskReminder] fuso: $e');
      return;
    }

    final quiet = getTaskQuietHours(_prefs);
    final wantsSystemAlarm = tasks.any(
      (task) => task.hasReminder && task.alertStyle == ReminderLevel.alarm,
    );
    var alarmStatus = await _systemAlarm.status();
    final expected = _occurrences(
      tasks,
      l10n,
      quiet,
      systemAlarmOn: alarmStatus == SystemAlarmStatus.authorized,
    );
    final peeked = await _androidMode(prompt: false);
    final peekedSignature = _signature(
      expected,
      peeked,
      l10n.localeName,
      quiet,
      alarmStatus,
    );
    final stored = _read();
    if (!force && stored.signature == peekedSignature) return;

    if (expected.isNotEmpty) {
      try {
        await _requestPermissions();
      } catch (e) {
        // Outro pedido já na tela (Android): a tarefa é agendada mesmo assim.
        debugPrint('[TaskReminder] permissão: $e');
      }
    }
    if (wantsSystemAlarm && alarmStatus == SystemAlarmStatus.notDetermined) {
      alarmStatus = await _systemAlarm.requestAuthorization();
    }
    final planned = alarmStatus == SystemAlarmStatus.authorized
        ? _occurrences(tasks, l10n, quiet, systemAlarmOn: true)
        : expected;
    final mode = await _androidMode(prompt: expected.isNotEmpty);
    await _apply(
      expected: planned,
      mode: mode,
      stored: stored,
      quiet: quiet,
      locale: l10n.localeName,
      alarmStatus: alarmStatus,
    );
    await _syncSystemAlarms(tasks, l10n, quiet);
  }

  /// Nível Alarme no iOS 26+: o primeiro aviso da janela vira alarme do
  /// sistema. A insistência seguinte continua nas notificações (sem som).
  ///
  /// Tarefa adiada segue a mesma regra, com o alarme na hora nova. O botão
  /// Adiar do alarme já se reagenda no iPhone, mas o do aviso não; aqui um
  /// alarme só, na hora guardada pelo Dart, substitui o que houver. Quando o
  /// silêncio ou o fim do dia tiram essa hora da agenda, o adiamento que a
  /// pessoa pediu no alarme continua.
  Future<void> _syncSystemAlarms(
    List<TaskItem> tasks,
    AppLocalizations l10n,
    TaskQuietHours quiet,
  ) async {
    final now = DateTime.now();
    final specs = <SystemAlarmSpec>[];
    final keepSnooze = <String>{};
    for (final task in tasks) {
      if (!task.hasReminder || task.alertStyle != ReminderLevel.alarm) continue;
      final fires = TaskPeriod.upcomingFires(
        task: task,
        now: now,
        quietHours: quiet,
      );
      final until = task.snoozedUntil;
      if (until != null && until.isAfter(now) && fires.firstOrNull != until) {
        keepSnooze.add(task.id);
      }
      if (fires.isEmpty) continue;
      final period = TaskPeriod.window(
        recurrence: task.recurrence,
        now: now,
        onceDate: task.onceDate,
      );
      specs.add(
        SystemAlarmSpec(
          ref: task.id,
          title: l10n.taskReminderTitle(task.title),
          stopLabel: l10n.taskNotificationActionComplete,
          snoozeLabel: l10n.taskNotificationActionSnooze,
          snoozeMinutes: task.naggingIntervalMinutes,
          payload: TaskReminderPayload(
            kind: taskReminderKind,
            taskId: task.id,
            title: task.title,
            periodKey: period.periodKey,
            alertStyle: task.alertStyle,
            minutes: task.naggingIntervalMinutes,
          ).encode(),
          at: fires.first,
        ),
      );
    }
    await _systemAlarm.replace(
      group: taskSystemAlarmGroup,
      alarms: specs,
      activeRefs: keepSnooze,
    );
  }

  Future<void> _apply({
    required List<_PlannedTask> expected,
    required AndroidScheduleMode mode,
    required _StoredSchedule stored,
    required TaskQuietHours quiet,
    required String locale,
    required SystemAlarmStatus alarmStatus,
  }) async {
    final nextIds = expected.map((item) => item.id).toSet();
    for (final id in stored.ids) {
      if (!nextIds.contains(id)) {
        await _plugin.cancel(id: id);
      }
    }

    for (final item in expected) {
      await _zoned(
        id: item.id,
        title: item.title,
        body: item.body,
        when: item.when,
        payload: item.payload,
        mode: mode,
        details: item.details,
      );
    }

    await _write(
      _StoredSchedule(
        ids: nextIds.toList(),
        signature: _signature(expected, mode, locale, quiet, alarmStatus),
      ),
    );
  }

  List<_PlannedTask> _occurrences(
    List<TaskItem> tasks,
    AppLocalizations l10n,
    TaskQuietHours quiet, {
    required bool systemAlarmOn,
  }) {
    final now = DateTime.now();
    final planned = <_PlannedTask>[];
    for (final task in tasks) {
      if (!task.hasReminder) continue;
      final period = TaskPeriod.window(
        recurrence: task.recurrence,
        now: now,
        onceDate: task.onceDate,
      );
      final fires = TaskPeriod.upcomingFires(
        task: task,
        now: now,
        quietHours: quiet,
      );
      for (var i = 0; i < fires.length; i++) {
        final at = fires[i];
        planned.add(
          _PlannedTask(
            id: taskNotificationId(
              taskId: task.id,
              periodKey: period.periodKey,
              slot: i,
            ),
            when: tz.TZDateTime(
              tz.local,
              at.year,
              at.month,
              at.day,
              at.hour,
              at.minute,
            ),
            title: l10n.taskReminderTitle(task.title),
            body: l10n.taskReminderBody,
            payload: TaskReminderPayload(
              kind: taskReminderKind,
              taskId: task.id,
              title: task.title,
              periodKey: period.periodKey,
              alertStyle: task.alertStyle,
              minutes: task.naggingIntervalMinutes,
            ).encode(),
            level: task.alertStyle,
            details: _details(
              l10n,
              task.alertStyle,
              systemAlarmOn: systemAlarmOn,
            ),
          ),
        );
      }
    }
    return planned;
  }

  Future<void> _zoned({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime when,
    required String payload,
    required AndroidScheduleMode mode,
    required NotificationDetails details,
  }) {
    return LocalNotificationScheduler.zonedSchedule(
      id: id,
      title: title,
      body: body,
      when: when,
      payload: payload,
      mode: mode,
      repeating: false,
      details: details,
    );
  }

  /// Com o alarme do sistema ligado ([systemAlarmOn]), a notificação do
  /// iPhone chega sem som: quem toca é o alarme.
  NotificationDetails _details(
    AppLocalizations l10n,
    ReminderLevel level, {
    bool systemAlarmOn = false,
  }) {
    final languageCode = l10n.localeName.split('_').first;
    final insistent = level == ReminderLevel.alarm;
    final alarmLike = level.atLeastHighlighted;
    final quietOnIos = systemAlarmOn && insistent;

    final darwin = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: !quietOnIos,
      presentBanner: true,
      presentList: true,
      interruptionLevel: quietOnIos
          ? InterruptionLevel.passive
          : alarmLike
          ? InterruptionLevel.timeSensitive
          : InterruptionLevel.active,
      categoryIdentifier: taskReminderCategoryId(languageCode),
    );

    return NotificationDetails(
      android: AndroidNotificationDetails(
        alarmLike ? 'task_reminders_alarm' : 'task_reminders',
        l10n.taskReminderChannelName,
        channelDescription: l10n.taskReminderChannelDesc,
        importance: alarmLike ? Importance.max : Importance.defaultImportance,
        priority: alarmLike ? Priority.high : Priority.defaultPriority,
        category: alarmLike
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.reminder,
        audioAttributesUsage: alarmLike
            ? AudioAttributesUsage.alarm
            : AudioAttributesUsage.notification,
        visibility: NotificationVisibility.public,
        fullScreenIntent: insistent,
        // FLAG_INSISTENT: o som repete até a pessoa responder.
        additionalFlags: insistent ? Int32List.fromList(const [4]) : null,
        icon: '@mipmap/ic_launcher',
        actions: [
          AndroidNotificationAction(
            taskActionComplete,
            l10n.taskNotificationActionComplete,
            showsUserInterface: false,
            cancelNotification: true,
            semanticAction: SemanticAction.markAsRead,
          ),
          AndroidNotificationAction(
            taskActionSnooze,
            l10n.taskNotificationActionSnooze,
            showsUserInterface: false,
            cancelNotification: true,
          ),
        ],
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
      // O pedido não chegou a abrir: fica para a próxima vez.
      await _prefs.remove(_exactPromptedKey);
      debugPrint('[TaskReminder] alarme exato: $e');
    }
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  Future<void> _requestPermissions() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    await _plugin
        .resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  Future<void> _ensureTimeZone() => LocalNotificationScheduler.ensureTimeZone();

  Future<void> _locked(Future<void> Function() action) {
    final next = _queue.then((_) => action());
    _queue = next.then((_) {}, onError: (_, _) {});
    return next;
  }

  String _signature(
    List<_PlannedTask> items,
    AndroidScheduleMode mode,
    String locale,
    TaskQuietHours quiet,
    SystemAlarmStatus alarmStatus,
  ) {
    final ids =
        items
            .map(
              (item) =>
                  '${item.id}@${item.when.toIso8601String()}:${item.level.storageKey}',
            )
            .toList()
          ..sort();
    return '${mode.name}|$locale|${alarmStatus.name}|${quiet.startHour}:${quiet.startMinute}-${quiet.endHour}:${quiet.endMinute}|${ids.join(',')}';
  }

  _StoredSchedule _read() {
    final raw = _prefs.getString(_scheduleKey);
    if (raw == null || raw.isEmpty) return const _StoredSchedule.empty();
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return const _StoredSchedule.empty();
      final ids = (map['ids'] as List<dynamic>? ?? const [])
          .map((id) => id as int)
          .toList();
      return _StoredSchedule(
        ids: ids,
        signature: map['signature'] as String? ?? '',
      );
    } catch (_) {
      return const _StoredSchedule.empty();
    }
  }

  Future<void> _write(_StoredSchedule stored) {
    return _prefs.setString(
      _scheduleKey,
      jsonEncode({'ids': stored.ids, 'signature': stored.signature}),
    );
  }
}

class _PlannedTask {
  const _PlannedTask({
    required this.id,
    required this.when,
    required this.title,
    required this.body,
    required this.payload,
    required this.level,
    required this.details,
  });

  final int id;
  final tz.TZDateTime when;
  final String title;
  final String body;
  final String payload;
  final ReminderLevel level;
  final NotificationDetails details;
}

class _StoredSchedule {
  const _StoredSchedule({required this.ids, required this.signature});

  const _StoredSchedule.empty() : ids = const [], signature = '';

  final List<int> ids;
  final String signature;
}
