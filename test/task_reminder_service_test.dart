import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/notifications/local_notifications_host.dart';
import 'package:noa/core/notifications/reminder_level.dart';
import 'package:noa/features/tasks/data/task_quiet_hours_prefs.dart';
import 'package:noa/features/tasks/data/task_repository.dart';
import 'package:noa/features/tasks/domain/task_item.dart';
import 'package:noa/features/tasks/domain/task_period.dart';
import 'package:noa/features/tasks/domain/task_quiet_hours.dart';
import 'package:noa/features/tasks/domain/task_reminder_schedule.dart';
import 'package:noa/features/tasks/service/task_reminder_service.dart';
import 'package:noa/integrations/system/system_alarm.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lembrete de tarefa contra um aparelho simulado: o teste olha o que ficou
/// agendado no sistema.
///
/// O serviço usa o relógio do aparelho. As tarefas daqui são pontuais e para
/// amanhã, então a janela inteira está no futuro a qualquer hora do teste.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = lookupAppLocalizations(const Locale('pt'));
  final now = DateTime.now();
  DateTime tomorrow(int hour, [int minute = 0]) =>
      DateTime(now.year, now.month, now.day + 1, hour, minute);

  late _Device device;
  late SharedPreferences prefs;
  late TaskRepository repo;
  late TaskReminderService service;

  Future<void> boot(TargetPlatform platform) async {
    device = _Device(platform)..install();
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    repo = TaskRepository(prefs);
    await repo.reload();
    service = TaskReminderService(prefs);
  }

  tearDown(() => device.uninstall());

  TaskItem task(
    String id, {
    String? time = '09:00',
    int every = 5,
    ReminderLevel level = ReminderLevel.notification,
    bool active = true,
    String? completedPeriodKey,
  }) => TaskItem(
    id: id,
    title: 'Tarefa $id',
    timeOfDay: time,
    recurrence: TaskRecurrence.once,
    onceDate: tomorrow(0),
    naggingIntervalMinutes: every,
    alertStyle: level,
    active: active,
    completedPeriodKey: completedPeriodKey,
  );

  Future<void> tap(_Scheduled notification, String action) =>
      service.applyResponse(
        NotificationResponse(
          id: notification.id,
          notificationResponseType:
              NotificationResponseType.selectedNotificationAction,
          actionId: action,
          payload: notification.payload,
        ),
        l10n,
        notifyUi: false,
      );

  group('agenda', () {
    setUp(() => boot(TargetPlatform.android));

    test('toca no horário e insiste no intervalo escolhido', () async {
      await service.syncAll([task('a', every: 20)], l10n);

      expect(device.times.take(4), [
        tomorrow(9),
        tomorrow(9, 20),
        tomorrow(9, 40),
        tomorrow(10),
      ]);
      // A insistência acaba com a janela da tarefa.
      expect(device.times.last.isBefore(tomorrow(24)), isTrue);
      // Nenhum toque repete sozinho toda semana.
      expect(device.pending.values.any((n) => n.repeats), isFalse);
    });

    test('sem horário ou inativa, não agenda nem pede permissão', () async {
      await service.syncAll([
        task('lista', time: null),
        task('parada', active: false),
      ], l10n);

      expect(device.pending, isEmpty);
      expect(device.count('requestNotificationsPermission'), 0);
    });

    test('tarefa apagada não deixa aviso órfão', () async {
      await service.syncAll([task('a'), task('b', time: '15:00')], l10n);
      expect(device.tasksPending, {'a', 'b'});

      await service.syncAll([task('a')], l10n);
      expect(device.tasksPending, {'a'});

      await service.syncAll(const [], l10n);
      expect(device.pending, isEmpty);
    });

    test('mudar o horário não deixa toque no horário antigo', () async {
      await service.syncAll([task('a', time: '08:00')], l10n);
      await service.syncAll([task('a', time: '18:00', every: 30)], l10n);

      expect(device.times.first, tomorrow(18));
      expect(device.times.every((t) => !t.isBefore(tomorrow(18))), isTrue);
    });

    test('abrir o app de novo sem mudança não reagenda', () async {
      await service.syncIfNeeded([task('a')], l10n);
      expect(device.pending, isNotEmpty);
      device.calls.clear();

      service = TaskReminderService(prefs);
      await service.syncIfNeeded([task('a')], l10n);

      expect(device.count('zonedSchedule'), 0);
      expect(device.count('cancel'), 0);
    });

    test('o horário silencioso empurra o aviso para o fim dele', () async {
      await setTaskQuietHours(
        prefs,
        const TaskQuietHours(
          startHour: 8,
          startMinute: 30,
          endHour: 10,
          endMinute: 15,
        ),
      );
      await service.syncAll([task('a'), task('b', time: '08:00')], l10n);

      final a = device.timesOf('a');
      expect(a.first, tomorrow(10, 15));
      final b = device.timesOf('b');
      expect(b.first, tomorrow(8));
      // A insistência para no silêncio e volta depois dele.
      expect(
        b.where(
          (t) => !t.isBefore(tomorrow(8, 30)) && t.isBefore(tomorrow(10, 15)),
        ),
        isEmpty,
      );
      expect(b, contains(tomorrow(10, 15)));
    });

    test('mudar o horário silencioso replaneja', () async {
      await service.syncIfNeeded([task('a', time: '06:00')], l10n);
      expect(device.times.first, tomorrow(7));

      await setTaskQuietHours(
        prefs,
        const TaskQuietHours(
          startHour: 22,
          startMinute: 0,
          endHour: 5,
          endMinute: 0,
        ),
      );
      await service.syncIfNeeded([task('a', time: '06:00')], l10n);
      expect(device.times.first, tomorrow(6));
    });
  });

  group('nível', () {
    test('no Android, define canal, volume de alarme e tela cheia', () async {
      await boot(TargetPlatform.android);
      for (final (level, channel, importance, loops) in [
        (
          ReminderLevel.notification,
          'task_reminders',
          Importance.defaultImportance,
          false,
        ),
        (
          ReminderLevel.highlighted,
          'task_reminders_alarm',
          Importance.max,
          false,
        ),
        (ReminderLevel.alarm, 'task_reminders_alarm', Importance.max, true),
      ]) {
        await service.syncAll([task('a', level: level)], l10n);
        for (final n in device.pending.values) {
          expect(n.details['channelId'], channel, reason: level.name);
          expect(n.details['importance'], importance.value, reason: level.name);
          expect(n.details['fullScreenIntent'], loops, reason: level.name);
          expect(
            n.details['additionalFlags'],
            loops ? [4] : null,
            reason: level.name,
          );
        }
      }
    });

    test('no iPhone, define a urgência do aviso', () async {
      await boot(TargetPlatform.iOS);
      for (final (level, interruption) in [
        (ReminderLevel.notification, InterruptionLevel.active),
        (ReminderLevel.highlighted, InterruptionLevel.timeSensitive),
        (ReminderLevel.alarm, InterruptionLevel.timeSensitive),
      ]) {
        await service.syncAll([task('a', level: level)], l10n);
        final d = device.pending.values.first.details;
        expect(d['interruptionLevel'], interruption.index, reason: level.name);
        expect(d['presentSound'], isTrue, reason: level.name);
      }
    });

    test('com o alarme do sistema, só o primeiro toque vira alarme', () async {
      await boot(TargetPlatform.iOS);
      device.alarmStatus = 'authorized';
      await service.syncAll([
        task('a', level: ReminderLevel.alarm),
        task('b'),
      ], l10n);

      final alarm = device.alarms.single;
      expect(alarm['ref'], 'a');
      expect(_at(alarm), tomorrow(9));
      expect(alarm['snoozeMinutes'], 5);
      for (final n in device.pending.values) {
        expect(n.details['presentSound'], n.taskId == 'b');
      }
    });
  });

  group('Concluir e Adiar', () {
    setUp(() => boot(TargetPlatform.android));

    test('Concluir para a insistência desta tarefa, e só dela', () async {
      final tasks = [task('a'), task('b')];
      await repo.saveAll(tasks);
      await service.syncAll(tasks, l10n);

      await tap(
        device.pending.values.firstWhere((n) => n.taskId == 'a'),
        taskActionComplete,
      );

      expect(device.tasksPending, {'b'});
      expect((await repo.getById('a'))!.completedPeriodKey, isNotNull);
      expect((await repo.getById('b'))!.completedPeriodKey, isNull);

      // Reabrir o app não traz a tarefa feita de volta.
      service = TaskReminderService(prefs);
      await service.syncIfNeeded(await repo.getTasks(), l10n);
      expect(device.tasksPending, {'b'});
    });

    test('conclusão da janela passada não cala a janela nova', () async {
      await service.syncAll([
        task('a', completedPeriodKey: _dayKey(now)),
      ], l10n);

      expect(device.times.first, tomorrow(9));
    });

    test('desmarcar a tarefa volta a avisar', () async {
      await repo.saveAll([task('a')]);
      await service.syncAll(await repo.getTasks(), l10n);
      await tap(device.pending.values.first, taskActionComplete);
      expect(device.pending, isEmpty);

      await repo.markIncomplete('a');
      await service.syncIfNeeded(await repo.getTasks(), l10n);

      expect(device.times.first, tomorrow(9));
    });

    test('Adiar usa o intervalo da tarefa e tira os toques de antes', () async {
      // Intervalo que cai amanhã ao meio-dia, para o adiamento passar das 09:00.
      final every = tomorrow(12).difference(DateTime.now()).inMinutes;
      await repo.saveAll([task('a', every: every)]);
      await service.syncAll(await repo.getTasks(), l10n);
      expect(device.times.first, tomorrow(9));
      final before = DateTime.now();

      await tap(device.pending.values.first, taskActionSnooze);

      final until = (await repo.getById('a'))!.snoozedUntil!;
      final target = before.add(Duration(minutes: every));
      expect(until.difference(target).inSeconds.abs(), lessThanOrEqualTo(30));
      expect(
        device.times.first,
        DateTime(until.year, until.month, until.day, until.hour, until.minute),
      );
      expect((await repo.getById('a'))!.completedPeriodKey, isNull);
    });

    test('dispensar o aviso não conclui nem adia', () async {
      await repo.saveAll([task('a')]);
      await service.syncAll(await repo.getTasks(), l10n);
      final first = device.pending.values.first;

      await service.applyResponse(
        NotificationResponse(
          id: first.id,
          notificationResponseType:
              NotificationResponseType.notificationDismissed,
          payload: first.payload,
        ),
        l10n,
        notifyUi: false,
      );

      final stored = (await repo.getById('a'))!;
      expect(stored.completedPeriodKey, isNull);
      expect(stored.snoozedUntil, isNull);
      expect(device.pending, isNotEmpty);
    });
  });

  test(
    'adiada fora do alarme, o alarme do sistema toca na hora nova',
    () async {
      await boot(TargetPlatform.iOS);
      device.alarmStatus = 'authorized';
      final every = tomorrow(12).difference(DateTime.now()).inMinutes;
      await repo.saveAll([task('a', every: every, level: ReminderLevel.alarm)]);
      await service.syncAll(await repo.getTasks(), l10n);

      await tap(device.pending.values.first, taskActionSnooze);

      // As notificações deste nível vão sem som, então precisa haver alarme.
      expect(device.pending.values.first.details['presentSound'], isFalse);
      final until = (await repo.getById('a'))!.snoozedUntil!;
      expect(device.alarms, hasLength(1));
      expect(_at(device.alarms.single).difference(until).inMinutes.abs(), 0);
    },
  );

  group('botão do alarme do sistema, aplicado na abertura do app', () {
    Future<void> alarmTap(SystemAlarmAction action, DateTime at) async {
      final response = LocalNotificationsHost.systemAlarmTapResponse(
        SystemAlarmTap(
          action: action,
          payload: TaskReminderPayload(
            kind: taskReminderKind,
            taskId: 'a',
            title: 'Tarefa a',
            periodKey: 'x',
          ).encode(),
          at: at,
        ),
      )!;
      await service.applyResponse(response, l10n, notifyUi: false);
    }

    setUp(() async {
      await boot(TargetPlatform.iOS);
      device.alarmStatus = 'authorized';
    });

    test('Concluir de ontem não conclui a tarefa de hoje', () async {
      await repo.saveAll([
        task(
          'a',
        ).copyWith(recurrence: TaskRecurrence.daily, clearOnceDate: true),
      ]);
      await alarmTap(
        SystemAlarmAction.stop,
        now.subtract(const Duration(days: 1)),
      );

      final stored = (await repo.getById('a'))!;
      expect(stored.completedPeriodKey, isNotNull);
      expect(TaskPeriod.isCompletedInCurrentPeriod(stored, now), isFalse);
    });

    test('Adiar conta da hora do toque, não da abertura', () async {
      final at = DateTime.now().subtract(const Duration(minutes: 50));
      await repo.saveAll([task('a', every: 60, level: ReminderLevel.alarm)]);
      await alarmTap(SystemAlarmAction.snooze, at);

      expect(
        (await repo.getById('a'))!.snoozedUntil,
        at.add(const Duration(minutes: 60)),
      );
      // A tarefa é de amanhã: a hora adiada não está na agenda, então o
      // adiamento do próprio alarme segue valendo.
      expect(device.keptSnoozes, {'a'});
    });
  });

  group('sem permissão', () {
    test('Android: negar tudo ainda agenda, no modo sem hora exata', () async {
      await boot(TargetPlatform.android);
      device
        ..notificationsGranted = false
        ..exactAlarms = false;
      await service.syncAll([task('a')], l10n);

      expect(device.times.first, tomorrow(9));
      expect(
        device.pending.values.map((n) => n.details['scheduleMode']).toSet(),
        {AndroidScheduleMode.inexactAllowWhileIdle.name},
      );
      expect(await service.notificationsEnabled(), isFalse);
      expect(await service.exactAlarmsAllowed(), isFalse);
    });

    test('Android: outro pedido aberto não deixa a tarefa sem aviso', () async {
      await boot(TargetPlatform.android);
      device
        ..exactAlarms = false
        ..permissionBusy = true;

      await service.syncAll([task('a')], l10n);

      expect(device.times.first, tomorrow(9));
    });

    test('iPhone: negar não derruba o agendamento', () async {
      await boot(TargetPlatform.iOS);
      device.notificationsGranted = false;
      await service.syncAll([task('a')], l10n);

      expect(device.times.first, tomorrow(9));
      expect(await service.notificationsEnabled(), isFalse);
      expect(await service.exactAlarmsAllowed(), isTrue);
    });
  });
}

String _dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime _at(Map<Object?, Object?> alarm) =>
    DateTime.fromMillisecondsSinceEpoch(alarm['atMs']! as int);

/// Aviso guardado no sistema simulado.
class _Scheduled {
  _Scheduled(Map<Object?, Object?> args)
    : id = args['id']! as int,
      payload = args['payload']! as String,
      at = DateTime.parse(args['scheduledDateTime']! as String),
      repeats = args['matchDateTimeComponents'] != null,
      details = args['platformSpecifics']! as Map<Object?, Object?>;

  final int id;
  final String payload;
  final DateTime at;
  final bool repeats;
  final Map<Object?, Object?> details;

  String get taskId => TaskReminderPayload.decode(payload)!.taskId;
}

/// Central de avisos do aparelho: guarda o que está agendado, apaga no
/// `cancel` e responde aos pedidos de permissão.
class _Device {
  _Device(this.platform);

  static const _plugin = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );
  static const _alarm = MethodChannel('dev.prism.lumen/system_alarm');
  static const _timezone = MethodChannel('flutter_timezone');

  final TargetPlatform platform;
  final pending = <int, _Scheduled>{};
  final calls = <MethodCall>[];

  /// Alarmes do sistema do grupo de tarefas.
  var alarms = <Map<Object?, Object?>>[];

  bool notificationsGranted = true;
  bool exactAlarms = true;

  /// Outro pedido de permissão já está na tela: o plugin devolve erro.
  bool permissionBusy = false;
  String alarmStatus = 'unsupported';

  /// Adiamentos do botão do alarme que o app mandou manter.
  Set<Object?> keptSnoozes = {};

  List<DateTime> get times => [for (final n in pending.values) n.at]..sort();

  List<DateTime> timesOf(String taskId) => [
    for (final n in pending.values)
      if (n.taskId == taskId) n.at,
  ]..sort();

  Set<String> get tasksPending => {for (final n in pending.values) n.taskId};

  int count(String method) => calls.where((c) => c.method == method).length;

  TestDefaultBinaryMessenger get _messenger =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void install() {
    debugDefaultTargetPlatformOverride = platform;
    if (platform == TargetPlatform.android) {
      AndroidFlutterLocalNotificationsPlugin.registerWith();
    } else {
      IOSFlutterLocalNotificationsPlugin.registerWith();
    }
    _messenger
      ..setMockMethodCallHandler(_plugin, _onPlugin)
      ..setMockMethodCallHandler(_alarm, _onAlarm)
      ..setMockMethodCallHandler(_timezone, (_) async => _hostZone());
  }

  void uninstall() {
    debugDefaultTargetPlatformOverride = null;
    for (final channel in [_plugin, _alarm, _timezone]) {
      _messenger.setMockMethodCallHandler(channel, null);
    }
  }

  Future<Object?> _onPlugin(MethodCall call) async {
    calls.add(call);
    switch (call.method) {
      case 'initialize':
        return true;
      case 'zonedSchedule':
        final item = _Scheduled(call.arguments as Map<Object?, Object?>);
        pending[item.id] = item;
        return null;
      case 'cancel':
        final args = call.arguments;
        pending.remove(args is Map ? args['id'] : args);
        return null;
      case 'canScheduleExactNotifications':
        return exactAlarms;
      case 'areNotificationsEnabled':
        return notificationsGranted;
      case 'checkPermissions':
        return {
          for (final key in [
            'isEnabled',
            'isSoundEnabled',
            'isAlertEnabled',
            'isBadgeEnabled',
            'isProvisionalEnabled',
            'isCriticalEnabled',
          ])
            key: notificationsGranted,
        };
      case 'requestNotificationsPermission':
      case 'requestPermissions':
        if (permissionBusy) throw _busy;
        return notificationsGranted;
      case 'requestExactAlarmsPermission':
        if (permissionBusy) throw _busy;
        return exactAlarms;
    }
    return null;
  }

  Future<Object?> _onAlarm(MethodCall call) async {
    switch (call.method) {
      case 'status':
        return alarmStatus;
      case 'replace':
        final args = call.arguments as Map<Object?, Object?>;
        keptSnoozes = {...args['activeRefs']! as List};
        // Sem autorização, o iOS não agenda nada.
        alarms = alarmStatus == 'authorized'
            ? (args['alarms']! as List).cast<Map<Object?, Object?>>()
            : [];
        return alarms.length;
    }
    return null;
  }

  static final _busy = PlatformException(
    code: 'permissionRequestInProgress',
    message: 'Another permission request is already in progress',
  );

  /// Fuso com o mesmo deslocamento do computador que roda o teste, para a
  /// hora do sistema e a do agendamento falarem do mesmo relógio.
  static String _hostZone() {
    final hours = DateTime.now().timeZoneOffset.inHours;
    if (hours == 0) return 'Etc/UTC';
    return 'Etc/GMT${hours > 0 ? '-' : '+'}${hours.abs()}';
  }
}
