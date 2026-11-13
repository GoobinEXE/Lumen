import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/notifications/local_notification_scheduler.dart';
import '../../../core/notifications/local_notifications_host.dart';
import '../../../core/notifications/reminder_level.dart';
import '../../../integrations/system/system_alarm.dart';
import '../data/medication_repository.dart';
import '../domain/medication.dart';
import '../domain/medication_log.dart';
import 'medication_notification_bus.dart';
import 'reminder_schedule.dart';

const _scheduleKey = 'noa_med_reminder_schedule_v1';
const _exactPromptedKey = 'noa_exact_alarm_prompted';
const _fullScreenPromptedKey = 'noa_full_screen_intent_prompted';

/// Grupo dos alarmes do sistema (AlarmKit) de dose.
const medicationSystemAlarmGroup = 'med';

/// Ref do alarme do sistema: um por remédio e horário.
String medicationSystemAlarmRef(String medicationId, String time) =>
    '$medicationId|$time';

class MedicationReminderService {
  MedicationReminderService(this._prefs, {SystemAlarm? systemAlarm})
    : _systemAlarm = systemAlarm ?? SystemAlarm();

  final SharedPreferences _prefs;
  final SystemAlarm _systemAlarm;
  FlutterLocalNotificationsPlugin get _plugin => LocalNotificationsHost.plugin;

  AppLocalizations? _l10n;
  Future<void> _queue = Future<void>.value();
  static bool _handlerBound = false;

  static Future<void> handleResponse(
    NotificationResponse response, {
    required bool notifyUi,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final l10n = lookupAppLocalizations(localeFromSystem());
      final service = MedicationReminderService(prefs);
      await service.initialize(l10n);

      final intent = reminderLaunchIntent(
        dismissed:
            response.notificationResponseType ==
            NotificationResponseType.notificationDismissed,
        selectedAction:
            response.notificationResponseType ==
            NotificationResponseType.selectedNotificationAction,
        actionId: response.actionId,
        payload: response.payload,
      );
      if (intent == ReminderLaunchIntent.openMedications) {
        MedicationNotificationBus.requestOpenMedications();
        return;
      }
      await service.applyResponse(response, l10n, notifyUi: notifyUi);
    } catch (e) {
      debugPrint('[MedicationReminder] resposta: $e');
    }
  }

  static Future<void> handleBackgroundResponse(NotificationResponse response) {
    return handleResponse(response, notifyUi: false);
  }

  Future<void> initialize(AppLocalizations l10n) async {
    _l10n = l10n;
    if (!_handlerBound) {
      LocalNotificationsHost.medicationHandler =
          (response, {required notifyUi}) {
            return handleResponse(response, notifyUi: notifyUi);
          };
      _handlerBound = true;
    }
    await LocalNotificationsHost.ensureInitialized(l10n);
  }

  Future<void> syncIfNeeded(List<Medication> meds, AppLocalizations l10n) {
    return _locked(() => _sync(meds, l10n, force: false));
  }

  Future<void> syncAll(List<Medication> meds, AppLocalizations l10n) {
    return _locked(() => _sync(meds, l10n, force: true));
  }

  Future<void> scheduleSnooze({
    required AppLocalizations l10n,
    required String logId,
    required String medicationId,
    required String medicationName,
    required String time,
    int minutes = 15,
    ReminderLevel level = ReminderLevel.alarm,
    bool confirm = false,
  }) {
    return _locked(() async {
      await initialize(l10n);
      await _ensureTimeZone();
      final mode = await _androidMode(prompt: false);
      final id = snoozeNotificationId(logId);
      final when = tz.TZDateTime.now(tz.local).add(Duration(minutes: minutes));
      await _zoned(
        id: id,
        title: l10n.medSnoozeNotificationTitle(medicationName),
        body: l10n.medSnoozeNotificationBody(minutes),
        when: when,
        payload: ReminderPayload(
          kind: medicationSnoozeKind,
          medicationId: medicationId,
          name: medicationName,
          time: time,
          logId: logId,
          minutes: minutes,
          confirm: confirm,
        ).encode(),
        mode: mode,
        repeating: false,
        details: _details(
          l10n,
          level,
          systemAlarmOn:
              level == ReminderLevel.alarm &&
              await _systemAlarm.status() == SystemAlarmStatus.authorized,
          confirm: confirm,
        ),
      );
      final stored = _read();
      final snoozes =
          stored.snoozes.where((item) => item.logId != logId).toList()
            ..add(_Snooze(id: id, medicationId: medicationId, logId: logId));
      await _write(stored.copyWith(snoozes: snoozes));
    });
  }

  Future<void> cancelSnooze(String logId) {
    return _locked(() async {
      final stored = _read();
      final match = stored.snoozes.where((item) => item.logId == logId);
      for (final item in match) {
        await _plugin.cancel(id: item.id);
      }
      await _cancelChecks(logId);
      final log = await MedicationRepository(_prefs).logById(logId);
      if (log != null) {
        await _systemAlarm.cancelSnoozes(
          group: medicationSystemAlarmGroup,
          ref: medicationSystemAlarmRef(
            log.medicationId,
            _hhmm(log.scheduledTime),
          ),
        );
      }
      await _write(
        stored.copyWith(
          snoozes: stored.snoozes.where((item) => item.logId != logId).toList(),
        ),
      );
    });
  }

  /// Agenda as perguntas "Tomou?" a partir de agora, trocando as anteriores.
  Future<void> scheduleDoseChecks({
    required AppLocalizations l10n,
    required MedicationLog log,
    required String time,
    ReminderLevel level = ReminderLevel.alarm,
  }) {
    return _locked(() async {
      await initialize(l10n);
      await _ensureTimeZone();
      await _cancelChecks(log.id);
      final mode = await _androidMode(prompt: false);
      final now = tz.TZDateTime.now(tz.local);
      // Pergunta discreta: no máximo Em destaque, sem tela cheia nem som
      // repetido.
      final checkLevel = level == ReminderLevel.notification
          ? ReminderLevel.notification
          : ReminderLevel.highlighted;
      for (var i = 0; i < doseCheckDelaysMinutes.length; i++) {
        await _zoned(
          id: doseCheckNotificationId(log.id, i),
          title: l10n.medDoseCheckTitle(log.medicationName),
          body: l10n.medDoseCheckBody,
          when: now.add(Duration(minutes: doseCheckDelaysMinutes[i])),
          payload: ReminderPayload(
            kind: medicationCheckKind,
            medicationId: log.medicationId,
            name: log.medicationName,
            time: time,
            logId: log.id,
            confirm: true,
          ).encode(),
          mode: mode,
          repeating: false,
          details: _checkDetails(l10n, checkLevel),
        );
      }
    });
  }

  Future<void> _cancelChecks(String logId) async {
    for (var i = 0; i < doseCheckDelaysMinutes.length; i++) {
      await _plugin.cancel(id: doseCheckNotificationId(logId, i));
    }
  }

  Future<void> applyResponse(
    NotificationResponse response,
    AppLocalizations l10n, {
    required bool notifyUi,
  }) async {
    final intent = reminderLaunchIntent(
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
      case ReminderLaunchIntent.ignore:
        return;
      case ReminderLaunchIntent.openMedications:
        if (notifyUi) MedicationNotificationBus.requestOpenMedications();
        return;
      case ReminderLaunchIntent.taken:
      case ReminderLaunchIntent.snooze:
      case ReminderLaunchIntent.acknowledge:
      case ReminderLaunchIntent.notYet:
        break;
    }

    final payload = ReminderPayload.decode(response.payload);
    if (payload == null) return;

    final repo = MedicationRepository(_prefs);
    await repo.reload();
    final log = await _logFor(repo, payload);
    if (log == null) return;

    final med = (await repo.getMedications())
        .where((item) => item.id == payload.medicationId)
        .firstOrNull;
    final level = med?.reminderLevel ?? ReminderLevel.alarm;

    switch (intent) {
      case ReminderLaunchIntent.taken:
        await repo.markAsTaken(log.id, DateTime.now());
        await cancelSnooze(log.id);
      case ReminderLaunchIntent.snooze:
        await repo.snoozeLog(log.id, 15);
        await scheduleSnooze(
          l10n: l10n,
          logId: log.id,
          medicationId: payload.medicationId,
          medicationName: payload.name,
          time: payload.time,
          minutes: 15,
          level: level,
          confirm: med?.confirmsDose ?? payload.confirm,
        );
      case ReminderLaunchIntent.acknowledge:
        // "Vou tomar": o aviso para, a dose espera a confirmação.
        await repo.acknowledgeLog(log.id, DateTime.now());
        await cancelSnooze(log.id);
        final acknowledged = await repo.logById(log.id) ?? log;
        if (!acknowledged.isTaken && !acknowledged.skipped) {
          await scheduleDoseChecks(
            l10n: l10n,
            log: acknowledged,
            time: payload.time,
            level: level,
          );
        }
      case ReminderLaunchIntent.notYet:
        final current = await repo.logById(log.id) ?? log;
        if (!current.isTaken && !current.skipped) {
          await scheduleDoseChecks(
            l10n: l10n,
            log: current,
            time: payload.time,
            level: level,
          );
        }
      case ReminderLaunchIntent.ignore:
      case ReminderLaunchIntent.openMedications:
        break;
    }

    if (notifyUi) MedicationNotificationBus.notifyDoseChanged();
  }

  Future<void> _sync(
    List<Medication> meds,
    AppLocalizations l10n, {
    required bool force,
  }) async {
    await initialize(l10n);
    await _ensureTimeZone();

    final wantsSystemAlarm = meds.any(
      (med) => med.active && med.reminderLevel == ReminderLevel.alarm,
    );
    var alarmStatus = await _systemAlarm.status();
    final expected = _occurrences(
      meds,
      l10n,
      systemAlarmOn: alarmStatus == SystemAlarmStatus.authorized,
    );
    final peeked = await _androidMode(prompt: false);
    final peekedSignature = _signature(
      expected,
      peeked,
      l10n.localeName,
      alarmStatus,
    );
    final stored = _read();
    if (!force && stored.signature == peekedSignature) return;

    if (expected.isNotEmpty) {
      await _requestPermissions();
    }
    if (wantsSystemAlarm && alarmStatus == SystemAlarmStatus.notDetermined) {
      alarmStatus = await _systemAlarm.requestAuthorization();
    }
    final planned = alarmStatus == SystemAlarmStatus.authorized
        ? _occurrences(meds, l10n, systemAlarmOn: true)
        : expected;
    final mode = await _androidMode(prompt: expected.isNotEmpty);
    await _apply(
      expected: planned,
      meds: meds,
      l10n: l10n,
      mode: mode,
      stored: stored,
      alarmStatus: alarmStatus,
    );
    await _syncSystemAlarms(meds, l10n);
  }

  /// Nível Alarme no iOS 26+: um alarme do sistema por remédio e horário,
  /// repetindo nos dias da semana do remédio.
  Future<void> _syncSystemAlarms(
    List<Medication> meds,
    AppLocalizations l10n,
  ) async {
    final specs = <SystemAlarmSpec>[];
    for (final med in meds) {
      if (!med.active || med.reminderLevel != ReminderLevel.alarm) continue;
      for (final raw in med.scheduledTimes) {
        final parts = raw.split(':');
        final hour = int.tryParse(parts.isEmpty ? '' : parts[0]);
        final minute = int.tryParse(parts.length > 1 ? parts[1] : '');
        if (hour == null || minute == null) continue;
        final time =
            '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
        specs.add(
          SystemAlarmSpec(
            ref: medicationSystemAlarmRef(med.id, time),
            title: l10n.medDoseReminderTitle(med.name),
            stopLabel: med.confirmsDose
                ? l10n.notificationActionWillTake
                : l10n.notificationActionTaken,
            snoozeLabel: l10n.notificationActionSnooze,
            payload: ReminderPayload(
              kind: medicationDoseKind,
              medicationId: med.id,
              name: med.name,
              time: time,
              confirm: med.confirmsDose,
            ).encode(),
            hour: hour,
            minute: minute,
            weekdays: med.daysOfWeek,
          ),
        );
      }
    }

    final now = DateTime.now();
    final logs = await MedicationRepository(_prefs).getLogsForDateReadOnly(now);
    final snoozedRefs = {
      for (final log in logs)
        if (log.takenAt == null &&
            !log.skipped &&
            log.snoozedUntil != null &&
            log.snoozedUntil!.isAfter(now))
          medicationSystemAlarmRef(log.medicationId, _hhmm(log.scheduledTime)),
    };
    await _systemAlarm.replace(
      group: medicationSystemAlarmGroup,
      alarms: specs,
      activeRefs: snoozedRefs,
    );
  }

  static String _hhmm(DateTime at) =>
      '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';

  Future<void> _apply({
    required List<_PlannedDose> expected,
    required List<Medication> meds,
    required AppLocalizations l10n,
    required AndroidScheduleMode mode,
    required _StoredSchedule stored,
    required SystemAlarmStatus alarmStatus,
  }) async {
    final nextIds = expected.map((item) => item.id).toSet();
    for (final id in stored.ids) {
      if (!nextIds.contains(id)) {
        await _plugin.cancel(id: id);
      }
    }

    final kept = <_Snooze>[];
    final activeIds = meds.map((med) => med.id).toSet();
    for (final snooze in stored.snoozes) {
      if (activeIds.contains(snooze.medicationId)) {
        kept.add(snooze);
      } else {
        await _plugin.cancel(id: snooze.id);
      }
    }

    for (final dose in expected) {
      await _zoned(
        id: dose.id,
        title: dose.title,
        body: dose.body,
        when: dose.when,
        payload: dose.payload,
        mode: mode,
        repeating: true,
        details: dose.details,
      );
    }

    await _write(
      _StoredSchedule(
        ids: nextIds.toList(),
        signature: _signature(expected, mode, l10n.localeName, alarmStatus),
        snoozes: kept,
      ),
    );
  }

  List<_PlannedDose> _occurrences(
    List<Medication> meds,
    AppLocalizations l10n, {
    required bool systemAlarmOn,
  }) {
    final now = tz.TZDateTime.now(tz.local);
    final planned = <_PlannedDose>[];
    for (final med in meds) {
      if (!med.active) continue;
      final details = _details(
        l10n,
        med.reminderLevel,
        systemAlarmOn: systemAlarmOn,
        confirm: med.confirmsDose,
      );
      final upcoming = upcomingDoseOccurrences(
        now: now,
        scheduledTimes: med.scheduledTimes,
        daysOfWeek: med.daysOfWeek,
      );
      for (final slot in upcoming) {
        planned.add(
          _PlannedDose(
            id: doseNotificationId(
              medicationId: med.id,
              time: slot.time,
              weekday: slot.weekday,
            ),
            when: tz.TZDateTime(
              tz.local,
              slot.at.year,
              slot.at.month,
              slot.at.day,
              slot.at.hour,
              slot.at.minute,
            ),
            title: l10n.medDoseReminderTitle(med.name),
            body: l10n.medDoseReminderBody,
            payload: ReminderPayload(
              kind: medicationDoseKind,
              medicationId: med.id,
              name: med.name,
              time: slot.time,
              confirm: med.confirmsDose,
            ).encode(),
            level: med.reminderLevel,
            confirm: med.confirmsDose,
            details: details,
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
    required bool repeating,
    required NotificationDetails details,
  }) {
    return LocalNotificationScheduler.zonedSchedule(
      id: id,
      title: title,
      body: body,
      when: when,
      payload: payload,
      mode: mode,
      repeating: repeating,
      details: details,
    );
  }

  /// Aviso local da dose. Com o alarme do sistema ligado ([systemAlarmOn]),
  /// a notificação do iPhone chega sem som: quem toca é o alarme, e ela fica
  /// na Central com Tomar e Adiar.
  ///
  /// Com [confirm], o botão principal é "Vou tomar": silencia sem marcar.
  NotificationDetails _details(
    AppLocalizations l10n,
    ReminderLevel level, {
    bool systemAlarmOn = false,
    bool confirm = false,
  }) {
    final languageCode = l10n.localeName.split('_').first;
    final quietOnIos = systemAlarmOn && level == ReminderLevel.alarm;
    final darwin = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: !quietOnIos,
      presentBanner: true,
      presentList: true,
      interruptionLevel: quietOnIos
          ? InterruptionLevel.passive
          : level.atLeastHighlighted
          ? InterruptionLevel.timeSensitive
          : InterruptionLevel.active,
      categoryIdentifier: confirm
          ? medicationDoseConfirmCategoryId(languageCode)
          : medicationDoseCategoryId(languageCode),
    );
    final loud = level.atLeastHighlighted;
    final alarm = level == ReminderLevel.alarm;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _androidChannelId(level),
        l10n.medReminderChannelName,
        channelDescription: l10n.medReminderChannelDesc,
        importance: loud ? Importance.max : Importance.defaultImportance,
        priority: loud ? Priority.high : Priority.defaultPriority,
        category: loud
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.reminder,
        audioAttributesUsage: loud
            ? AudioAttributesUsage.alarm
            : AudioAttributesUsage.notification,
        visibility: NotificationVisibility.public,
        fullScreenIntent: alarm,
        // FLAG_INSISTENT: o som repete até a pessoa responder.
        additionalFlags: alarm ? Int32List.fromList(const [4]) : null,
        icon: '@mipmap/ic_launcher',
        actions: [
          confirm
              ? AndroidNotificationAction(
                  medicationActionAcknowledge,
                  l10n.notificationActionWillTake,
                  showsUserInterface: false,
                  cancelNotification: true,
                )
              : AndroidNotificationAction(
                  medicationActionTaken,
                  l10n.notificationActionTaken,
                  showsUserInterface: false,
                  cancelNotification: true,
                  semanticAction: SemanticAction.markAsRead,
                ),
          AndroidNotificationAction(
            medicationActionSnooze,
            l10n.notificationActionSnooze,
            showsUserInterface: false,
            cancelNotification: true,
          ),
        ],
      ),
      iOS: darwin,
      macOS: darwin,
    );
  }

  /// Pergunta "Tomou?": aviso sem tela cheia nem som repetido.
  NotificationDetails _checkDetails(
    AppLocalizations l10n,
    ReminderLevel level,
  ) {
    final languageCode = l10n.localeName.split('_').first;
    final darwin = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      presentBanner: true,
      presentList: true,
      interruptionLevel: level.atLeastHighlighted
          ? InterruptionLevel.timeSensitive
          : InterruptionLevel.active,
      categoryIdentifier: medicationCheckCategoryId(languageCode),
    );
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _androidChannelId(level),
        l10n.medReminderChannelName,
        channelDescription: l10n.medReminderChannelDesc,
        importance: level.atLeastHighlighted
            ? Importance.high
            : Importance.defaultImportance,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
        visibility: NotificationVisibility.public,
        icon: '@mipmap/ic_launcher',
        actions: [
          AndroidNotificationAction(
            medicationActionTaken,
            l10n.notificationActionTookIt,
            showsUserInterface: false,
            cancelNotification: true,
            semanticAction: SemanticAction.markAsRead,
          ),
          AndroidNotificationAction(
            medicationActionNotYet,
            l10n.notificationActionNotYet,
            showsUserInterface: false,
            cancelNotification: true,
          ),
        ],
      ),
      iOS: darwin,
      macOS: darwin,
    );
  }

  /// Canal Android é imutável depois de criado: um por nível.
  /// `medication_reminders` segue sendo o do alarme (padrão de antes).
  static String _androidChannelId(ReminderLevel level) {
    switch (level) {
      case ReminderLevel.notification:
        return 'medication_reminders_quiet';
      case ReminderLevel.highlighted:
        return 'medication_reminders_highlight';
      case ReminderLevel.alarm:
        return 'medication_reminders';
    }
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
    final granted = await android.requestExactAlarmsPermission();
    if (granted == true) return AndroidScheduleMode.alarmClock;
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  /// Pedido único na 1ª abertura: notificações, full-screen e alarmes exatos.
  /// Devolve o resultado do pedido de notificação; nulo quando a plataforma
  /// não informa.
  Future<bool?> requestLaunchPermissions() async {
    final l10n = _l10n ?? lookupAppLocalizations(localeFromSystem());
    await initialize(l10n);
    final granted = await _requestPermissions();
    await _androidMode(prompt: true);
    return granted;
  }

  Future<bool?> _requestPermissions() async {
    bool? granted;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    granted = await android?.requestNotificationsPermission();
    if (!(_prefs.getBool(_fullScreenPromptedKey) ?? false)) {
      await _prefs.setBool(_fullScreenPromptedKey, true);
      await android?.requestFullScreenIntentPermission();
    }
    final ios = await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    granted ??= ios;
    final macos = await _plugin
        .resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    return granted ?? macos;
  }

  Future<MedicationLog?> _logFor(
    MedicationRepository repo,
    ReminderPayload payload,
  ) async {
    final logId = payload.logId;
    if (logId != null) {
      final existing = await repo.logById(logId);
      if (existing != null) return existing;
    }
    return repo.ensureDoseLog(
      medicationId: payload.medicationId,
      medicationName: payload.name,
      scheduled: scheduledOnToday(payload.time),
    );
  }

  Future<void> _ensureTimeZone() => LocalNotificationScheduler.ensureTimeZone();

  Future<void> _locked(Future<void> Function() action) {
    final next = _queue.then((_) => action());
    _queue = next.then((_) {}, onError: (_, _) {});
    return next;
  }

  String _signature(
    List<_PlannedDose> doses,
    AndroidScheduleMode mode,
    String locale,
    SystemAlarmStatus alarmStatus,
  ) {
    final ids =
        doses
            .map(
              (dose) =>
                  '${dose.id}:${dose.level.storageKey}${dose.confirm ? ':c' : ''}',
            )
            .toList()
          ..sort();
    return '${mode.name}|$locale|${alarmStatus.name}|${ids.join(',')}';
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
      final snoozes = (map['snoozes'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map(
            (item) => _Snooze(
              id: item['id'] as int,
              medicationId: item['medicationId'] as String,
              logId: item['logId'] as String,
            ),
          )
          .toList();
      return _StoredSchedule(
        ids: ids,
        signature: map['signature'] as String? ?? '',
        snoozes: snoozes,
      );
    } catch (_) {
      return const _StoredSchedule.empty();
    }
  }

  Future<void> _write(_StoredSchedule stored) {
    return _prefs.setString(
      _scheduleKey,
      jsonEncode({
        'ids': stored.ids,
        'signature': stored.signature,
        'snoozes': [
          for (final item in stored.snoozes)
            {
              'id': item.id,
              'medicationId': item.medicationId,
              'logId': item.logId,
            },
        ],
      }),
    );
  }
}

Locale localeFromSystem() {
  final code = PlatformDispatcher.instance.locale.languageCode.toLowerCase();
  switch (code) {
    case 'en':
      return const Locale('en');
    case 'ja':
      return const Locale('ja');
    case 'es':
      return const Locale('es');
    default:
      return const Locale('pt');
  }
}

class _PlannedDose {
  const _PlannedDose({
    required this.id,
    required this.when,
    required this.title,
    required this.body,
    required this.payload,
    required this.level,
    required this.confirm,
    required this.details,
  });

  final int id;
  final tz.TZDateTime when;
  final String title;
  final String body;
  final String payload;
  final ReminderLevel level;
  final bool confirm;
  final NotificationDetails details;
}

class _Snooze {
  const _Snooze({
    required this.id,
    required this.medicationId,
    required this.logId,
  });

  final int id;
  final String medicationId;
  final String logId;
}

class _StoredSchedule {
  const _StoredSchedule({
    required this.ids,
    required this.signature,
    required this.snoozes,
  });

  const _StoredSchedule.empty()
    : ids = const [],
      signature = '',
      snoozes = const [];

  final List<int> ids;
  final String signature;
  final List<_Snooze> snoozes;

  _StoredSchedule copyWith({
    List<int>? ids,
    String? signature,
    List<_Snooze>? snoozes,
  }) {
    return _StoredSchedule(
      ids: ids ?? this.ids,
      signature: signature ?? this.signature,
      snoozes: snoozes ?? this.snoozes,
    );
  }
}
