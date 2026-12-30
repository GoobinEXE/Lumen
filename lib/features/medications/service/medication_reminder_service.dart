import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:uuid/uuid.dart';

import '../../../core/notifications/local_notification_scheduler.dart';
import '../../../core/notifications/local_notifications_host.dart';
import '../../../core/notifications/reminder_level.dart';
import '../../../core/time/lumen_day_store.dart';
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

  /// Fila única por armazenamento: a tela e a resposta do aviso usam serviços
  /// diferentes e mexem na mesma agenda.
  static final Expando<Future<void>> _queues = Expando();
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

  /// Reagenda só o que mudou: remédio, horário, idioma, fuso ou dose
  /// resolvida antes da hora. Com [prompt] falso, nunca pede permissão.
  Future<void> syncIfNeeded(
    List<Medication> meds,
    AppLocalizations l10n, {
    bool prompt = true,
  }) {
    return _locked(() => _sync(meds, l10n, force: false, prompt: prompt));
  }

  Future<void> syncAll(List<Medication> meds, AppLocalizations l10n) {
    return _locked(() => _sync(meds, l10n, force: true, prompt: true));
  }

  /// Avisa de novo em [minutes]. Com [fromSystemAlarm], o adiamento veio do
  /// botão do alarme do iPhone, que já se reagendou: a notificação vai sem
  /// som. Adiado no app ou no aviso, nenhum alarme volta a tocar, então quem
  /// toca é a notificação.
  Future<void> scheduleSnooze({
    required AppLocalizations l10n,
    required String logId,
    required String medicationId,
    required String medicationName,
    required String time,
    int minutes = 15,
    ReminderLevel level = ReminderLevel.alarm,
    bool confirm = false,
    bool fromSystemAlarm = false,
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
              fromSystemAlarm &&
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

  /// A dose não pede mais aviso: sai o adiamento, a pergunta "Já tomou?" e o
  /// aviso que já chegou na Central. Chame [syncIfNeeded] em seguida, que
  /// também cala o horário de hoje quando ele ainda não tocou.
  Future<void> cancelSnooze(String logId) {
    return _locked(() async {
      final stored = _read();
      final match = stored.snoozes.where((item) => item.logId == logId);
      for (final item in match) {
        await _plugin.cancel(id: item.id);
      }
      await _cancelChecks(logId);
      var signature = stored.signature;
      final log = await MedicationRepository(_prefs).logById(logId);
      if (log != null) {
        final delivered = await _deliveredIds();
        final slotIds = _slotIds(
          log.medicationId,
          _hhmm(log.scheduledTime),
          log.scheduledTime.weekday,
        );
        for (final id in slotIds.where(delivered.contains)) {
          // Tirar da Central apaga também o agendamento com o mesmo id: a
          // assinatura marcada faz a próxima sincronização repor a semana.
          signature = '${_baseOf(stored.signature)}#?';
          await _plugin.cancel(id: id);
        }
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
          signature: signature,
          snoozes: stored.snoozes.where((item) => item.logId != logId).toList(),
        ),
      );
    });
  }

  /// Avisos que estão na Central agora.
  Future<Set<int>> _deliveredIds() async {
    try {
      final active = await _plugin.getActiveNotifications();
      return {
        for (final item in active)
          if (item.id != null) item.id!,
      };
    } catch (_) {
      return const {};
    }
  }

  /// Todos os ids que um horário pode usar: o semanal e os avisos únicos.
  static List<int> _slotIds(String medicationId, String time, int weekday) => [
    doseNotificationId(
      medicationId: medicationId,
      time: time,
      weekday: weekday,
    ),
    for (var week = 1; week <= maxSettledSlotWeeks; week++)
      doseWeekNotificationId(
        medicationId: medicationId,
        time: time,
        weekday: weekday,
        week: week,
      ),
  ];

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
    final med = (await repo.getMedications())
        .where((item) => item.id == payload.medicationId)
        .firstOrNull;
    // O toque no alarme do iPhone só chega aqui na próxima abertura do app.
    final at = LocalNotificationsHost.tappedAt(response);
    final log = await _logFor(repo, payload, med, at);
    if (log == null) return;

    final level = med?.reminderLevel ?? ReminderLevel.alarm;

    switch (intent) {
      case ReminderLaunchIntent.taken:
        // Toque repetido num aviso velho não muda a hora já gravada.
        if (!log.isTaken) await repo.markAsTaken(log.id, at);
        await cancelSnooze(log.id);
      case ReminderLaunchIntent.snooze:
        // Aviso velho na Central: dose já tomada não volta a tocar.
        if (log.isTaken) break;
        final minutes = 15 - DateTime.now().difference(at).inMinutes;
        // O alarme adiado já voltou a tocar antes de o app abrir.
        if (minutes < 1) break;
        await repo.snoozeLog(log.id, minutes);
        await scheduleSnooze(
          l10n: l10n,
          logId: log.id,
          medicationId: payload.medicationId,
          medicationName: payload.name,
          time: payload.time,
          minutes: minutes,
          level: level,
          confirm: med?.confirmsDose ?? payload.confirm,
          // Só o toque no alarme chega sem id de notificação.
          fromSystemAlarm: response.id == null,
        );
      case ReminderLaunchIntent.acknowledge:
        // "Vou tomar": o aviso para, a dose espera a confirmação.
        await repo.acknowledgeLog(log.id, at);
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

    if (intent == ReminderLaunchIntent.taken ||
        intent == ReminderLaunchIntent.acknowledge) {
      await _locked(
        () async => _sync(
          await repo.getMedications(),
          l10n,
          force: false,
          prompt: false,
        ),
      );
    }

    if (notifyUi) MedicationNotificationBus.notifyDoseChanged();
  }

  Future<void> _sync(
    List<Medication> meds,
    AppLocalizations l10n, {
    required bool force,
    required bool prompt,
  }) async {
    await initialize(l10n);
    await _ensureTimeZone();

    final logs = await MedicationRepository(_prefs).getAllLogs();
    final wantsSystemAlarm = meds.any(
      (med) => med.active && med.reminderLevel == ReminderLevel.alarm,
    );
    var alarmStatus = await _systemAlarm.status();
    var slots = _weekSlots(
      meds,
      logs,
      l10n,
      systemAlarmOn: alarmStatus == SystemAlarmStatus.authorized,
    );
    final peeked = await _androidMode(prompt: false);
    final peekedSignature = _signature(
      slots,
      peeked,
      l10n.localeName,
      alarmStatus,
    );
    final stored = _read();
    if (!force && stored.signature == peekedSignature) return;

    // Tomar, pular ou desfazer muda só a dose de hoje: nada de pedido de
    // permissão por causa disso.
    final ask =
        prompt &&
        (force || _baseOf(stored.signature) != _baseOf(peekedSignature));
    if (ask && slots.isNotEmpty) {
      try {
        await _requestPermissions();
      } catch (e) {
        // Outro pedido já na tela (Android): a dose é agendada mesmo assim.
        debugPrint('[MedicationReminder] permissão: $e');
      }
    }
    if (ask &&
        wantsSystemAlarm &&
        alarmStatus == SystemAlarmStatus.notDetermined) {
      alarmStatus = await _systemAlarm.requestAuthorization();
      if (alarmStatus == SystemAlarmStatus.authorized) {
        slots = _weekSlots(meds, logs, l10n, systemAlarmOn: true);
      }
    }
    final mode = await _androidMode(prompt: ask && slots.isNotEmpty);
    await _apply(
      slots: slots,
      meds: meds,
      l10n: l10n,
      mode: mode,
      stored: stored,
      alarmStatus: alarmStatus,
    );
    await _syncSystemAlarms(slots, logs, l10n);
  }

  /// Nível Alarme no iOS 26+: um alarme do sistema por remédio e horário,
  /// repetindo nos dias da semana do remédio. O dia de uma dose já resolvida
  /// sai da repetição e volta como alarmes únicos nas semanas seguintes.
  Future<void> _syncSystemAlarms(
    List<_DoseSlot> slots,
    List<MedicationLog> logs,
    AppLocalizations l10n,
  ) async {
    final weeks = _settledWeeks(slots);
    final byRef = <String, List<_DoseSlot>>{};
    for (final slot in slots) {
      if (slot.medication.reminderLevel != ReminderLevel.alarm) continue;
      final ref = medicationSystemAlarmRef(slot.medication.id, slot.time);
      (byRef[ref] ??= []).add(slot);
    }

    final specs = <SystemAlarmSpec>[];
    byRef.forEach((ref, days) {
      final med = days.first.medication;
      final time = days.first.time;
      SystemAlarmSpec spec({List<int> weekdays = const [], DateTime? at}) =>
          SystemAlarmSpec(
            ref: ref,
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
            hour: at == null ? days.first.when.hour : null,
            minute: at == null ? days.first.when.minute : null,
            weekdays: weekdays,
            at: at,
          );

      final weekly = [
        for (final slot in days)
          if (!slot.settled) slot.weekday,
      ];
      // Sem dia nenhum, o iOS leria a hora como um alarme único para hoje.
      if (weekly.isNotEmpty) specs.add(spec(weekdays: weekly));
      for (final slot in days.where((slot) => slot.settled)) {
        for (var week = 1; week <= weeks; week++) {
          specs.add(spec(at: slot.weeksLater(week)));
        }
      }
    });

    // O alarme adiado no botão só chega aos registros quando o app aplica o
    // toque. Até lá ele fica; sai quando a dose que tocou já foi resolvida.
    final now = DateTime.now();
    final lastDay = now.subtract(const Duration(hours: 24));
    final settledRefs = {
      for (final log in logs)
        if (log.isSettled &&
            !log.scheduledTime.isAfter(now) &&
            log.scheduledTime.isAfter(lastDay))
          medicationSystemAlarmRef(log.medicationId, _hhmm(log.scheduledTime)),
    };
    await _systemAlarm.replace(
      group: medicationSystemAlarmGroup,
      alarms: specs,
      activeRefs: byRef.keys.toSet().difference(settledRefs),
    );
  }

  static String _hhmm(DateTime at) =>
      '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';

  Future<void> _apply({
    required List<_DoseSlot> slots,
    required List<Medication> meds,
    required AppLocalizations l10n,
    required AndroidScheduleMode mode,
    required _StoredSchedule stored,
    required SystemAlarmStatus alarmStatus,
  }) async {
    final expected = _notifications(slots, l10n);
    final nextIds = expected.map((item) => item.id).toSet();
    final stale = stored.ids.where((id) => !nextIds.contains(id)).toList();
    if (stale.isNotEmpty) {
      // Aviso único que já tocou e espera resposta na Central continua lá.
      final delivered = await _deliveredIds();
      final weekIds = {
        for (final slot in slots)
          ..._slotIds(slot.medication.id, slot.time, slot.weekday).skip(1),
      };
      for (final id in stale) {
        if (delivered.contains(id) && weekIds.contains(id)) continue;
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

    // A pergunta "Já tomou?" do remédio apagado sai junto. Ela dura 30 min,
    // então bastam as doses recentes.
    final recent = DateTime.now().subtract(const Duration(days: 2));
    for (final log in await MedicationRepository(_prefs).getAllLogs()) {
      if (log.awaitsConfirmation &&
          !activeIds.contains(log.medicationId) &&
          log.scheduledTime.isAfter(recent)) {
        await _cancelChecks(log.id);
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
        repeating: dose.weekly,
        details: dose.details,
      );
    }

    await _write(
      _StoredSchedule(
        ids: nextIds.toList(),
        signature: _signature(slots, mode, l10n.localeName, alarmStatus),
        snoozes: kept,
      ),
    );
  }

  /// Cada horário e dia da semana dos remédios ativos, com o próximo toque e
  /// se a dose desse toque já foi tomada ou pulada.
  List<_DoseSlot> _weekSlots(
    List<Medication> meds,
    List<MedicationLog> logs,
    AppLocalizations l10n, {
    required bool systemAlarmOn,
  }) {
    final now = tz.TZDateTime.now(tz.local);
    final clock = readLumenDayClock(_prefs);
    final slots = <_DoseSlot>[];
    for (final med in meds) {
      if (!med.active) continue;
      final details = _details(
        l10n,
        med.reminderLevel,
        systemAlarmOn: systemAlarmOn,
        confirm: med.confirmsDose,
      );
      final seen = <int>{};
      final upcoming = upcomingDoseOccurrences(
        now: now,
        scheduledTimes: med.scheduledTimes,
        daysOfWeek: med.daysOfWeek,
      );
      for (final next in upcoming) {
        final slot = _DoseSlot(
          medication: med,
          time: next.time,
          weekday: next.weekday,
          when: tz.TZDateTime(
            tz.local,
            next.at.year,
            next.at.month,
            next.at.day,
            next.at.hour,
            next.at.minute,
          ),
          settled: isDoseSettled(
            medication: med,
            at: next.at,
            logs: logs,
            clock: clock,
          ),
          details: details,
        );
        if (seen.add(slot.id)) slots.add(slot);
      }
    }
    return slots;
  }

  static int _settledWeeks(List<_DoseSlot> slots) => settledSlotWeeks(
    slots: slots.length,
    settled: slots.where((slot) => slot.settled).length,
  );

  /// Avisos que o aparelho deve guardar. O normal é um semanal por horário e
  /// dia. iOS e Android leem no aviso semanal só o dia e a hora e ignoram a
  /// data do primeiro toque, então a dose já resolvida troca o semanal por
  /// avisos únicos a partir da semana que vem. Depois do horário, a próxima
  /// sincronização volta ao semanal.
  List<_PlannedDose> _notifications(
    List<_DoseSlot> slots,
    AppLocalizations l10n,
  ) {
    final weeks = _settledWeeks(slots);
    final planned = <_PlannedDose>[];
    for (final slot in slots) {
      final med = slot.medication;
      _PlannedDose dose(int id, tz.TZDateTime when, {required bool weekly}) =>
          _PlannedDose(
            id: id,
            when: when,
            weekly: weekly,
            title: l10n.medDoseReminderTitle(med.name),
            body: l10n.medDoseReminderBody,
            payload: ReminderPayload(
              kind: medicationDoseKind,
              medicationId: med.id,
              name: med.name,
              time: slot.time,
              weekday: slot.weekday,
              confirm: med.confirmsDose,
            ).encode(),
            details: slot.details,
          );
      if (!slot.settled) {
        planned.add(dose(slot.id, slot.when, weekly: true));
        continue;
      }
      for (var week = 1; week <= weeks; week++) {
        planned.add(
          dose(
            doseWeekNotificationId(
              medicationId: med.id,
              time: slot.time,
              weekday: slot.weekday,
              week: week,
            ),
            slot.weeksLater(week),
            weekly: false,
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
    try {
      final granted = await android.requestExactAlarmsPermission();
      if (granted == true) return AndroidScheduleMode.alarmClock;
    } catch (e) {
      // O pedido não chegou a abrir: fica para a próxima vez.
      await _prefs.remove(_exactPromptedKey);
      debugPrint('[MedicationReminder] alarme exato: $e');
    }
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
    Medication? med,
    DateTime at,
  ) async {
    final logId = payload.logId;
    if (logId != null) {
      final existing = await repo.logById(logId);
      if (existing != null) return existing;
    }
    final scheduled = doseSlotFor(
      time: payload.time,
      at: at,
      weekday: payload.weekday,
      daysOfWeek: med?.daysOfWeek ?? const [],
    );
    if (med != null && med.scheduledTimes.contains(payload.time)) {
      // Sem abrir o app no dia, a dose ainda não tem registro. Cria antes de
      // procurar: `ensureDoseLog` devolveria a outra dose do mesmo dia.
      await repo.addExternalLog(
        MedicationLog(
          id: const Uuid().v4(),
          medicationId: med.id,
          medicationName: '${med.name} ${med.dosage}',
          scheduledTime: scheduled,
        ),
      );
    }
    return repo.ensureDoseLog(
      medicationId: payload.medicationId,
      medicationName: payload.name,
      scheduled: scheduled,
    );
  }

  Future<void> _ensureTimeZone() => LocalNotificationScheduler.ensureTimeZone();

  Future<void> _locked(Future<void> Function() action) {
    final previous = _queues[_prefs] ?? Future<void>.value();
    final next = previous.then((_) => action());
    _queues[_prefs] = next.then((_) {}, onError: (_, _) {});
    return next;
  }

  /// Agenda da semana e, depois do `#`, as doses de hoje já resolvidas.
  String _signature(
    List<_DoseSlot> slots,
    AndroidScheduleMode mode,
    String locale,
    SystemAlarmStatus alarmStatus,
  ) {
    final ids = [
      for (final slot in slots)
        '${slot.id}:${slot.medication.reminderLevel.storageKey}'
            '${slot.medication.confirmsDose ? ':c' : ''}',
    ]..sort();
    final settled = [
      for (final slot in slots)
        if (slot.settled)
          '${slot.id}@${slot.when.year}-${slot.when.month}-${slot.when.day}',
    ]..sort();
    // O aviso semanal fica preso ao fuso em que foi agendado: em outro fuso,
    // reagenda para a dose seguir a hora do aparelho.
    final base =
        '${mode.name}|$locale|${alarmStatus.name}|${tz.local.name}|${ids.join(',')}';
    return settled.isEmpty ? base : '$base#${settled.join(',')}';
  }

  static String _baseOf(String signature) => signature.split('#').first;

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

/// Um horário de remédio num dia da semana.
class _DoseSlot {
  const _DoseSlot({
    required this.medication,
    required this.time,
    required this.weekday,
    required this.when,
    required this.settled,
    required this.details,
  });

  final Medication medication;
  final String time;
  final int weekday;

  /// Próximo toque.
  final tz.TZDateTime when;

  /// A dose de [when] já foi tomada ou pulada.
  final bool settled;
  final NotificationDetails details;

  int get id => doseNotificationId(
    medicationId: medication.id,
    time: time,
    weekday: weekday,
  );

  /// O mesmo horário de relógio, [weeks] semanas depois.
  tz.TZDateTime weeksLater(int weeks) => tz.TZDateTime(
    when.location,
    when.year,
    when.month,
    when.day + 7 * weeks,
    when.hour,
    when.minute,
  );
}

class _PlannedDose {
  const _PlannedDose({
    required this.id,
    required this.when,
    required this.weekly,
    required this.title,
    required this.body,
    required this.payload,
    required this.details,
  });

  final int id;
  final tz.TZDateTime when;
  final bool weekly;
  final String title;
  final String body;
  final String payload;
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
