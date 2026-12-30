import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/notifications/local_notifications_background.dart';
import 'package:noa/core/notifications/local_notifications_host.dart';
import 'package:noa/core/notifications/reminder_level.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/core/time/lumen_day.dart';
import 'package:noa/features/medications/data/medication_repository.dart';
import 'package:noa/features/medications/domain/dose_event_merge.dart';
import 'package:noa/features/medications/domain/medication.dart';
import 'package:noa/features/medications/domain/medication_log.dart';
import 'package:noa/features/medications/presentation/providers/medication_providers.dart';
import 'package:noa/features/medications/service/medication_reminder_service.dart';
import 'package:noa/features/medications/service/reminder_schedule.dart';
import 'package:noa/features/tasks/data/task_quiet_hours_prefs.dart';
import 'package:noa/features/tasks/domain/task_quiet_hours.dart';
import 'package:noa/integrations/system/system_alarm.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

/// Lembrete de dose contra um aparelho simulado: o teste olha o que ficou
/// agendado no sistema, e não a ordem das chamadas.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final l10n = lookupAppLocalizations(const Locale('pt'));
  late _Device device;
  late SharedPreferences prefs;
  late MedicationRepository repo;
  late MedicationReminderService service;

  Future<void> boot(
    TargetPlatform platform, {
    Map<String, Object> stored = const {},
  }) async {
    device = _Device(platform)..install();
    SharedPreferences.setMockInitialValues(stored);
    prefs = await SharedPreferences.getInstance();
    repo = MedicationRepository(prefs);
    await repo.reload();
    service = MedicationReminderService(prefs);
  }

  tearDown(() => device.uninstall());

  Medication med(
    String id, {
    List<String> times = const ['08:00'],
    List<int> days = const [1, 2, 3, 4, 5, 6, 7],
    ReminderLevel level = ReminderLevel.alarm,
    bool active = true,
    bool? confirm,
  }) => Medication(
    id: id,
    name: 'Remédio $id',
    dosage: '10 mg',
    scheduledTimes: times,
    daysOfWeek: days,
    reminderLevel: level,
    active: active,
    confirmDose: confirm,
    remainingStock: 10,
  );

  Future<void> saveAll(List<Medication> meds) async {
    for (final m in meds) {
      await repo.saveMedication(m);
    }
  }

  /// O aviso semanal do dia de hoje. A semana tem um por dia e cada um fala
  /// da dose do seu dia, então o teste não pode pegar qualquer um.
  _Scheduled todays({String? medicationId, String? time}) {
    final weekday = DateTime.now().weekday;
    return device.pending.values.firstWhere((n) {
      final p = ReminderPayload.decode(n.payload)!;
      return p.weekday == weekday &&
          (medicationId == null || p.medicationId == medicationId) &&
          (time == null || p.time == time);
    });
  }

  /// Toque num botão do aviso, pelo mesmo caminho do app.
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

    test('um aviso por horário em cada dia escolhido, toda semana', () async {
      await service.syncAll([
        med('a', times: ['08:00', '20:30'], days: [1, 3, 5]),
      ], l10n);

      expect(
        device.pending.values.map((n) => (n.at.weekday, _hhmm(n.at))).toSet(),
        {
          for (final day in [1, 3, 5])
            for (final time in ['08:00', '20:30']) (day, time),
        },
      );
      expect(device.pending, hasLength(6));
      final now = DateTime.now();
      for (final n in device.pending.values) {
        expect(n.weekly, isTrue);
        expect(n.at.isAfter(now), isTrue);
        expect(n.at.difference(now), lessThanOrEqualTo(_week));
        expect(ReminderPayload.decode(n.payload)?.time, _hhmm(n.at));
      }
    });

    test(
      'remédio inativo ou sem horário não agenda nem pede permissão',
      () async {
        await service.syncAll([
          med('parado', active: false),
          med('livre', times: const []),
          med('sem-dia', days: const []),
        ], l10n);

        expect(device.pending, isEmpty);
        expect(device.count('requestNotificationsPermission'), 0);
      },
    );

    test('remédio apagado não deixa aviso órfão', () async {
      final a = med('a', times: ['08:00', '14:00']);
      final b = med('b', times: ['22:00']);
      await service.syncAll([a, b], l10n);
      expect(device.pending, hasLength(21));

      await service.syncAll([a], l10n);

      expect(device.medicationsPending, {'a'});
      expect(device.pending, hasLength(14));

      await service.syncAll(const [], l10n);
      expect(device.pending, isEmpty);
    });

    test('trocar o horário tira o aviso do horário antigo', () async {
      await service.syncAll([
        med('a', times: ['08:00']),
      ], l10n);
      await service.syncAll([
        med('a', times: ['09:15']),
      ], l10n);

      expect(device.pending.values.map((n) => _hhmm(n.at)).toSet(), {'09:15'});
      expect(device.pending, hasLength(7));
    });

    test('abrir o app de novo sem mudança não reagenda', () async {
      await service.syncIfNeeded([med('a')], l10n);
      expect(device.count('zonedSchedule'), 7);
      device.calls.clear();

      // Serviço novo, mesma pasta de dados: o app fechou e abriu.
      service = MedicationReminderService(prefs);
      await service.syncIfNeeded([med('a')], l10n);

      expect(device.count('zonedSchedule'), 0);
      expect(device.count('cancel'), 0);
    });

    test('mudar o nível ou a confirmação reagenda', () async {
      await service.syncIfNeeded([med('a')], l10n);
      await service.syncIfNeeded([
        med('a', level: ReminderLevel.notification),
      ], l10n);
      expect(device.android.map((d) => d['channelId']).toSet(), {
        'medication_reminders_quiet',
      });

      await service.syncIfNeeded([
        med('a', level: ReminderLevel.notification, confirm: true),
      ], l10n);
      expect(
        device.pending.values.every(
          (n) => ReminderPayload.decode(n.payload)!.confirm,
        ),
        isTrue,
      );
    });

    test('em outro fuso, a dose das 08:00 volta a ser 08:00 de lá', () async {
      final home = tz.local;
      addTearDown(() => tz.setLocalLocation(home));
      await service.syncIfNeeded([med('a')], l10n);
      final other = tz.getLocation(
        home.name == 'Asia/Tokyo' ? 'Europe/Lisbon' : 'Asia/Tokyo',
      );

      // O app abriu depois da viagem, com o mesmo remédio.
      tz.setLocalLocation(other);
      service = MedicationReminderService(prefs);
      await service.syncIfNeeded([med('a')], l10n);

      expect(device.pending.values.map((n) => n.zone).toSet(), {other.name});
      expect(device.pending.values.map((n) => _hhmm(n.at)).toSet(), {'08:00'});
    });

    test('horário silencioso das tarefas não mexe no remédio', () async {
      await setTaskQuietHours(
        prefs,
        const TaskQuietHours(
          startHour: 0,
          startMinute: 0,
          endHour: 23,
          endMinute: 59,
        ),
      );
      await service.syncAll([
        med('a', times: ['03:00', '23:30']),
      ], l10n);

      expect(device.pending.values.map((n) => _hhmm(n.at)).toSet(), {
        '03:00',
        '23:30',
      });
      expect(device.pending, hasLength(14));
    });
  });

  group('nível no Android', () {
    setUp(() => boot(TargetPlatform.android));

    Future<Map<Object?, Object?>> details(ReminderLevel level) async {
      await service.syncAll([med('a', level: level)], l10n);
      return device.android.first;
    }

    test('Notificação chega num canal comum', () async {
      final d = await details(ReminderLevel.notification);
      expect(d['channelId'], 'medication_reminders_quiet');
      expect(d['importance'], Importance.defaultImportance.value);
      expect(d['fullScreenIntent'], isFalse);
      expect(d['additionalFlags'], isNull);
    });

    test('Em destaque usa o volume de alarme, sem tela cheia', () async {
      final d = await details(ReminderLevel.highlighted);
      expect(d['channelId'], 'medication_reminders_highlight');
      expect(d['importance'], Importance.max.value);
      expect(d['audioAttributesUsage'], AudioAttributesUsage.alarm.value);
      expect(d['fullScreenIntent'], isFalse);
      expect(d['additionalFlags'], isNull);
    });

    test('Alarme abre em tela cheia e repete o som', () async {
      final d = await details(ReminderLevel.alarm);
      expect(d['channelId'], 'medication_reminders');
      expect(d['importance'], Importance.max.value);
      expect(d['audioAttributesUsage'], AudioAttributesUsage.alarm.value);
      expect(d['fullScreenIntent'], isTrue);
      expect(d['additionalFlags'], [4]);
    });
  });

  group('nível no iPhone', () {
    setUp(() => boot(TargetPlatform.iOS));

    test('Notificação é comum; os outros são urgentes e com som', () async {
      for (final (level, interruption) in [
        (ReminderLevel.notification, InterruptionLevel.active),
        (ReminderLevel.highlighted, InterruptionLevel.timeSensitive),
        // Sem AlarmKit, Alarme chega como Em destaque.
        (ReminderLevel.alarm, InterruptionLevel.timeSensitive),
      ]) {
        await service.syncAll([med('a', level: level)], l10n);
        final d = device.pending.values.first.details;
        expect(d['interruptionLevel'], interruption.index, reason: level.name);
        expect(d['presentSound'], isTrue, reason: level.name);
      }
      expect(device.alarms['med'] ?? const [], isEmpty);
    });

    test('com o alarme do sistema, quem toca é ele', () async {
      device.alarmStatus = 'authorized';
      await service.syncAll([
        med('a', times: ['08:00', '20:00'], days: [1, 2]),
        med('b', level: ReminderLevel.highlighted),
      ], l10n);

      final alarms = device.alarms['med']!;
      expect(alarms.map((a) => a['ref']), ['a|08:00', 'a|20:00']);
      expect(alarms.first['weekdays'], [1, 2]);
      for (final n in device.pending.values) {
        final own = ReminderPayload.decode(n.payload)!.medicationId == 'a';
        // A notificação do remédio com alarme fica na Central, sem som.
        expect(n.details['presentSound'], !own);
      }
    });

    test('o primeiro Alarme pede o acesso e já liga', () async {
      device.alarmStatus = 'notDetermined';
      device.alarmAnswer = 'authorized';
      await service.syncAll([med('a')], l10n);

      expect(device.alarms['med'], hasLength(1));
      expect(
        device.pending.values.every((n) => n.details['presentSound'] == false),
        isTrue,
      );
    });

    test('acesso ao alarme negado: a notificação continua com som', () async {
      device.alarmStatus = 'notDetermined';
      device.alarmAnswer = 'denied';
      await service.syncAll([med('a')], l10n);

      expect(
        device.pending.values.every((n) => n.details['presentSound'] == true),
        isTrue,
      );
    });
  });

  group('Tomar e Adiar', () {
    setUp(() => boot(TargetPlatform.android));

    /// Doses do dia de [day], como a tela de Remédios lê.
    Future<List<MedicationLog>> logsOf(DateTime day) =>
        repo.getLogsForDateReadOnly(day);

    test('Tomar marca só a dose do horário do aviso', () async {
      final now = DateTime.now();
      // Dois horários que já passaram ou são de agora, em qualquer hora.
      final times = [_hhmm(now), '00:00'];
      final meds = [
        med('a', times: times, confirm: false),
        med('b', times: times, confirm: false),
      ];
      await saveAll(meds);
      await repo.getLogsForDate(now);
      await service.syncAll(meds, l10n);

      final aviso = todays(medicationId: 'a', time: '00:00');
      await tap(aviso, medicationActionTaken);
      await tap(aviso, medicationActionTaken);

      final taken = [
        for (final log in await logsOf(now))
          if (log.isTaken) (log.medicationId, _hhmm(log.scheduledTime)),
      ];
      expect(taken, [('a', '00:00')]);
      // Dois toques no mesmo aviso descontam uma dose só.
      expect((await repo.getMedications()).first.remainingStock, 9);
      expect((await repo.getMedications()).last.remainingStock, 10);
    });

    test(
      'Tomar depois da virada marca a dose que tocou, não a de hoje à noite',
      () async {
        // O próximo toque deste horário é daqui a 2 h; o aviso na tela é o da
        // ocorrência anterior (dose das 23:50 tomada à 00:10, por exemplo).
        final next = DateTime.now().add(const Duration(hours: 2));
        final rang = DateTime(
          next.year,
          next.month,
          next.day - 1,
          next.hour,
          next.minute,
        );
        final m = med('a', times: [_hhmm(next)], confirm: false);
        await saveAll([m]);
        await repo.getLogsForDate(rang);
        await repo.getLogsForDate(next);
        await service.syncAll([m], l10n);

        final aviso = device.pending.values.firstWhere(
          (n) => n.at.weekday == rang.weekday,
        );
        await tap(aviso, medicationActionTaken);

        expect((await logsOf(rang)).single.isTaken, isTrue);
        expect((await logsOf(next)).single.isTaken, isFalse);
      },
    );

    test(
      'sem abrir o app no dia, a segunda dose também é registrada',
      () async {
        final now = DateTime.now();
        final times = ['00:00', _hhmm(now)];
        final m = med('a', times: times, confirm: false);
        await saveAll([m]);
        await service.syncAll([m], l10n);
        if (times.toSet().length == 1) return;

        for (final time in times) {
          await tap(todays(time: time), medicationActionTaken);
        }

        final logs = await logsOf(now);
        expect(logs, hasLength(2));
        expect(logs.every((l) => l.isTaken), isTrue);
        expect((await repo.getMedications()).single.remainingStock, 8);
      },
    );

    test('Adiar empurra 15 min e mantém os avisos da semana', () async {
      final m = med('a', times: ['00:00'], confirm: false);
      await saveAll([m]);
      await service.syncAll([m], l10n);
      final weekly = device.pending.keys.toSet();
      final before = DateTime.now();

      await tap(todays(), medicationActionSnooze);

      final again = device.pending.values.singleWhere(
        (n) => !weekly.contains(n.id),
      );
      expect(again.weekly, isFalse);
      _expectIn(again.at, before, 15);
      expect(device.pending.keys.toSet().containsAll(weekly), isTrue);

      final log = (await logsOf(before)).single;
      expect(log.isTaken, isFalse);
      _expectIn(log.snoozedUntil!, before, 15);
      expect((await repo.getMedications()).single.remainingStock, 10);

      // Tomar no aviso adiado encerra a mesma dose e tira o adiamento.
      await tap(again, medicationActionTaken);
      expect((await repo.logById(log.id))!.isTaken, isTrue);
      expect(device.pending.keys.toSet(), weekly);
    });

    test('Adiar duas vezes deixa um aviso adiado só', () async {
      final m = med('a', times: ['00:00'], confirm: false);
      await saveAll([m]);
      await service.syncAll([m], l10n);
      final aviso = todays();

      await tap(aviso, medicationActionSnooze);
      await tap(aviso, medicationActionSnooze);

      expect(device.pending.values.where((n) => !n.weekly), hasLength(1));
    });

    test('Adiar num aviso velho não lembra dose já tomada', () async {
      final m = med('a', times: ['00:00'], confirm: false);
      await saveAll([m]);
      await service.syncAll([m], l10n);
      final aviso = todays();
      await tap(aviso, medicationActionTaken);

      await tap(aviso, medicationActionSnooze);

      expect(device.pending.values.where((n) => !n.weekly), isEmpty);
    });

    test('apagar o remédio tira também o aviso adiado', () async {
      final m = med('a', times: ['00:00'], confirm: false);
      await saveAll([m]);
      await service.syncAll([m], l10n);
      await tap(todays(), medicationActionSnooze);

      await repo.deleteMedication('a');
      await service.syncAll(await repo.getMedications(), l10n);

      expect(device.pending, isEmpty);
    });

    test('dispensar o aviso não grava nada', () async {
      final m = med('a', times: ['00:00']);
      await saveAll([m]);
      await service.syncAll([m], l10n);
      final aviso = todays();

      await service.applyResponse(
        NotificationResponse(
          id: aviso.id,
          notificationResponseType:
              NotificationResponseType.notificationDismissed,
          payload: aviso.payload,
        ),
        l10n,
        notifyUi: false,
      );

      expect(await repo.getAllLogs(), isEmpty);
    });
  });

  group('Adiar com o alarme do sistema ligado', () {
    setUp(() async {
      await boot(TargetPlatform.iOS);
      device.alarmStatus = 'authorized';
      final m = med('a', times: ['00:00'], confirm: false);
      await saveAll([m]);
      await service.syncAll([m], l10n);
    });

    _Scheduled snoozed() => device.pending.values.singleWhere((n) => !n.weekly);

    test('pelo aviso ou pelo app, a dose adiada volta com som', () async {
      await tap(todays(), medicationActionSnooze);

      // Nenhum alarme do sistema foi criado para o adiamento: se a
      // notificação chegasse muda, nada tocaria.
      expect(snoozed().details['presentSound'], isTrue);
      expect(
        snoozed().details['interruptionLevel'],
        InterruptionLevel.timeSensitive.index,
      );
    });

    test(
      'toque de ontem no alarme, aplicado hoje, é da dose de ontem',
      () async {
        final now = DateTime.now();
        final yesterday = DateTime(now.year, now.month, now.day - 1, 0, 5);
        final response = LocalNotificationsHost.systemAlarmTapResponse(
          SystemAlarmTap(
            action: SystemAlarmAction.stop,
            payload: ReminderPayload(
              kind: medicationDoseKind,
              medicationId: 'a',
              name: 'Remédio a',
              time: '00:00',
            ).encode(),
            at: yesterday,
          ),
        )!;
        await service.applyResponse(response, l10n, notifyUi: false);

        final log = (await repo.getAllLogs()).single;
        expect(
          log.scheduledTime,
          DateTime(yesterday.year, yesterday.month, yesterday.day),
        );
        expect(log.takenAt, yesterday);
      },
    );

    test('Adiar de ontem no alarme não volta a tocar hoje', () async {
      final response = LocalNotificationsHost.systemAlarmTapResponse(
        SystemAlarmTap(
          action: SystemAlarmAction.snooze,
          payload: todays().payload,
          at: DateTime.now().subtract(const Duration(hours: 20)),
        ),
      )!;
      await service.applyResponse(response, l10n, notifyUi: false);

      expect(device.pending.values.where((n) => !n.weekly), isEmpty);
    });

    test('pelo botão do alarme, o alarme já volta a tocar sozinho', () async {
      final response = LocalNotificationsHost.systemAlarmTapResponse(
        SystemAlarmTap(
          action: SystemAlarmAction.snooze,
          payload: todays().payload,
          at: DateTime.now(),
        ),
      )!;
      await service.applyResponse(response, l10n, notifyUi: false);

      expect(snoozed().details['presentSound'], isFalse);
    });
  });

  group('confirmação da dose', () {
    late Medication m;

    setUp(() async {
      await boot(TargetPlatform.android);
      m = med('a', times: ['00:00']);
      await saveAll([m]);
      await service.syncAll([m], l10n);
    });

    List<_Scheduled> checks() =>
        device.pending.values
            .where(
              (n) =>
                  ReminderPayload.decode(n.payload)!.kind ==
                  medicationCheckKind,
            )
            .toList()
          ..sort((a, b) => a.at.compareTo(b.at));

    Future<MedicationLog> log() async => (await repo.getAllLogs()).single;

    test('Vou tomar pergunta em 10, 20 e 30 min sem marcar a dose', () async {
      final before = DateTime.now();
      await tap(todays(), medicationActionAcknowledge);

      expect(checks(), hasLength(3));
      for (final (i, minutes) in [10, 20, 30].indexed) {
        _expectIn(checks()[i].at, before, minutes);
        // Pergunta discreta mesmo no nível Alarme.
        expect(checks()[i].details['fullScreenIntent'], isFalse);
        expect(checks()[i].details['additionalFlags'], isNull);
      }
      expect((await log()).isTaken, isFalse);
      expect((await log()).awaitsConfirmation, isTrue);
      expect((await repo.getMedications()).single.remainingStock, 10);
    });

    test('Tomei confirma a dose e cala as outras perguntas', () async {
      await tap(todays(), medicationActionAcknowledge);
      await tap(checks().first, medicationActionTaken);

      expect(checks(), isEmpty);
      expect((await log()).isTaken, isTrue);
      expect((await repo.getMedications()).single.remainingStock, 9);
      // Os avisos da semana seguem.
      expect(device.pending, hasLength(7));
    });

    test('Tomei com o app fechado também confirma a dose', () async {
      await tap(todays(), medicationActionAcknowledge);
      final check = checks().first;
      localNotificationsBackground(
        NotificationResponse(
          id: check.id,
          notificationResponseType:
              NotificationResponseType.selectedNotificationAction,
          actionId: medicationActionTaken,
          payload: check.payload,
        ),
      );
      // O ponto de entrada do isolate não devolve Future.
      for (var i = 0; i < 100 && checks().isNotEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await repo.reload();

      expect((await log()).isTaken, isTrue);
      expect(checks(), isEmpty);
    });

    test('Ainda não recomeça a série em vez de somar', () async {
      await tap(todays(), medicationActionAcknowledge);
      final before = DateTime.now();
      await tap(checks().first, medicationActionNotYet);

      expect(checks(), hasLength(3));
      _expectIn(checks().first.at, before, 10);
      expect((await log()).isTaken, isFalse);
    });

    test('tomar ou pular no app cala as perguntas', () async {
      await tap(todays(), medicationActionAcknowledge);
      await repo.markAsTaken((await log()).id, DateTime.now());
      await service.cancelSnooze((await log()).id);
      expect(checks(), isEmpty);
    });

    test('Vou tomar numa dose já tomada não abre perguntas', () async {
      final aviso = todays();
      await tap(aviso, medicationActionTaken);
      await tap(aviso, medicationActionAcknowledge);

      expect(checks(), isEmpty);
      expect((await log()).isTaken, isTrue);
    });

    test('apagar o remédio cala as perguntas dele', () async {
      final other = med('b', times: ['00:00']);
      await saveAll([other]);
      await service.syncAll([m, other], l10n);
      for (final id in ['a', 'b']) {
        final aviso = device.pending.values.firstWhere(
          (n) => ReminderPayload.decode(n.payload)!.medicationId == id,
        );
        await tap(aviso, medicationActionAcknowledge);
      }
      expect(checks(), hasLength(6));

      await repo.deleteMedication('a');
      await service.syncAll(await repo.getMedications(), l10n);

      expect(device.medicationsPending, {'b'});
      expect(checks(), hasLength(3));
    });
  });

  // A pessoa toma a melatonina das 22:00 às 20:00: nada toca às 22:00.
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    group('dose resolvida antes da hora, ${platform.name}', () {
      late DateTime now;

      /// Horário de daqui a 2 h; perto da meia-noite, já é o dia seguinte.
      late DateTime next;

      /// Outro horário, 5 h adiante.
      late DateTime later;

      setUp(() async {
        await boot(platform);
        if (platform == TargetPlatform.iOS) device.alarmStatus = 'authorized';
        now = DateTime.now();
        DateTime ahead(int hours) => DateTime(
          now.year,
          now.month,
          now.day,
          now.hour + hours,
          now.minute,
        );
        next = ahead(2);
        later = ahead(5);
      });

      DateTime plus(DateTime at, int days) =>
          DateTime(at.year, at.month, at.day + days, at.hour, at.minute);

      Set<DateTime> rings(int days) => device.rings(now, plus(now, days));

      Future<MedicationLog> logAt(DateTime at, [String id = 'a']) async {
        await repo.getLogsForDate(at);
        return (await repo.getAllLogs()).singleWhere(
          (l) => l.medicationId == id && l.scheduledTime == at,
        );
      }

      Future<void> resync() async => service.syncIfNeeded(
        await repo.getMedications(),
        l10n,
        prompt: false,
      );

      Future<MedicationLog> start(Medication m, [DateTime? at]) async {
        await saveAll([m]);
        await service.syncAll([m], l10n);
        device.calls.clear();
        return logAt(at ?? next, m.id);
      }

      Future<void> take(MedicationLog log) async {
        await repo.markAsTaken(log.id, DateTime.now());
        await service.cancelSnooze(log.id);
        await resync();
      }

      test('tomada: cala só este toque, em todos os níveis', () async {
        for (final level in ReminderLevel.values) {
          final id = level.name;
          final m = med(id, times: [_hhmm(next), _hhmm(later)], level: level);
          final log = await start(m);
          expect(rings(1), {next, later}, reason: id);

          await take(log);

          expect(rings(1), {later}, reason: id);
          expect(rings(29), {
            for (var d = 0; d < 29; d++) ...{
              if (d > 0) plus(next, d),
              plus(later, d),
            },
          }, reason: id);
          await repo.deleteMedication(id);
        }
      });

      test('pulada também cala', () async {
        final log = await start(med('a', times: [_hhmm(next)]));
        await repo.skipLog(log.id, 'x');
        await service.cancelSnooze(log.id);
        await resync();
        expect(rings(1), isEmpty);
        expect(rings(8), contains(plus(next, 7)));
      });

      test('desfazer traz o aviso de volta, sem sobra', () async {
        final log = await start(med('a', times: [_hhmm(next)]));
        final before = device.pending.keys.toSet();
        await take(log);
        await repo.undoDose(log.id);
        await resync();
        expect(device.pending.keys.toSet(), before);
        expect(rings(1), {next});
      });

      test('remédio de um dia na semana não toca hoje', () async {
        // Sem dia na repetição, o iOS tocaria a hora uma vez, hoje.
        final log = await start(
          med('a', times: [_hhmm(next)], days: [next.weekday]),
        );
        await take(log);
        expect(rings(6), isEmpty);
        expect(rings(22), {plus(next, 7), plus(next, 14), plus(next, 21)});
        for (final alarm in device.alarms['med'] ?? const []) {
          expect(alarm['atMs'], isNotNull);
        }
      });

      test('outro remédio no mesmo horário continua', () async {
        final a = med('a', times: [_hhmm(next)]);
        await saveAll([
          med('b', times: [_hhmm(next)]),
        ]);
        final log = await start(a);
        await take(log);
        expect(rings(1), {next});
        final today = device.pending.values.where((n) => n.at == next);
        expect(
          today.map((n) => ReminderPayload.decode(n.payload)!.medicationId),
          ['b'],
        );
      });

      test('marcar a dose não pede permissão', () async {
        final log = await start(med('a', times: [_hhmm(next)]));
        device.notificationsGranted = false;
        await take(log);
        for (final method in [
          'requestNotificationsPermission',
          'requestPermissions',
          'requestExactAlarmsPermission',
          'requestFullScreenIntentPermission',
        ]) {
          expect(device.count(method), 0, reason: method);
        }
      });

      test('sem mudança, sincronizar de novo não reagenda', () async {
        await take(await start(med('a', times: [_hhmm(next)])));
        device.calls.clear();
        await resync();
        expect(device.count('zonedSchedule'), 0);
      });

      test('muitos remédios não passam do limite do iPhone', () async {
        final times = [_hhmm(next), _hhmm(later)];
        final meds = [for (final id in 'abcd'.split('')) med(id, times: times)];
        await saveAll(meds);
        await service.syncAll(meds, l10n);
        for (final m in meds) {
          await take(await logAt(next, m.id));
          await take(await logAt(later, m.id));
        }
        expect(device.pending, hasLength(56));
        expect(rings(1), isEmpty);
        expect(rings(8), containsAll([plus(next, 7), plus(later, 7)]));
      });

      test('horário de dormir movido depois de tomado segue calado', () async {
        final m = med(
          'a',
          times: [_hhmm(next)],
        ).copyWith(bedtimeOffsetMinutes: 0);
        await take(await start(m));
        // Mesma noite, 20 min depois, pode cruzar a meia-noite.
        final moved = next.add(const Duration(minutes: 20));
        const clock = LumenDayClock();
        // Perto das 05:00 os dois horários são de noites diferentes.
        if (clock.scheduleDayOf(next) != clock.scheduleDayOf(moved)) return;
        final changed = m.copyWith(scheduledTimes: [_hhmm(moved)]);
        await repo.saveMedication(changed);
        await repo.getLogsForPersonDay(clock.scheduleDayOf(moved), clock);
        await service.syncAll([changed], l10n);
        expect(rings(1), isEmpty);
        expect(rings(8), contains(plus(moved, 7)));
      });

      test('Tomei no aviso adiado, com o app fechado, não deixa nada para '
          'hoje', () async {
        final log = await start(med('a', times: [_hhmm(next)], confirm: false));
        await repo.snoozeLog(log.id, 15);
        await service.scheduleSnooze(
          l10n: l10n,
          logId: log.id,
          medicationId: 'a',
          medicationName: 'Remédio a',
          time: _hhmm(next),
        );
        final snoozed = device.pending.values.singleWhere((n) => !n.weekly);
        await MedicationReminderService.handleBackgroundResponse(
          NotificationResponse(
            id: snoozed.id,
            notificationResponseType:
                NotificationResponseType.selectedNotificationAction,
            actionId: medicationActionTaken,
            payload: snoozed.payload,
          ),
        );
        expect((await repo.logById(log.id))!.isTaken, isTrue);
        expect(rings(1), isEmpty);
        expect(rings(8), contains(plus(next, 7)));
      });

      group('pela tela de Remédios', () {
        late ProviderContainer container;
        late TodayMedicationLogsNotifier notifier;

        Future<MedicationLog> open() async {
          final log = await start(med('a', times: [_hhmm(next)]));
          container = ProviderContainer(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              appLocalizationsProvider.overrideWithValue(l10n),
            ],
          );
          addTearDown(container.dispose);
          notifier = container.read(todayMedicationLogsProvider.notifier);
          return log;
        }

        /// A tela não espera os avisos: espera a fila esvaziar.
        Future<void> settle() async {
          for (var i = 0; i < 20; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 5));
          }
        }

        test('tomar, desfazer e pular', () async {
          final log = await open();
          await notifier.markTaken(log.id);
          await settle();
          expect(rings(1), isEmpty);

          await notifier.undo(log.id);
          await settle();
          expect(rings(1), {next});

          await notifier.skip(log.id, 'x');
          await settle();
          expect(rings(1), isEmpty);
        });

        test('toques rápidos terminam no último estado', () async {
          final log = await open();
          await Future.wait([
            notifier.markTaken(log.id),
            notifier.undo(log.id),
            notifier.markTaken(log.id),
          ]);
          await settle();
          final taken = (await repo.logById(log.id))!.isTaken;
          expect(rings(1), taken ? isEmpty : {next});

          await notifier.undo(log.id);
          await notifier.markTaken(log.id);
          await notifier.undo(log.id);
          await settle();
          expect(rings(1), {next});
        });

        test('dose resolvida fora da tela cala na volta ao app', () async {
          final log = await open();
          await settle();
          await repo.applyHealthDoses(
            HealthDoseMerge(
              added: const [],
              updated: [
                MedicationLog(
                  id: log.id,
                  medicationId: 'a',
                  medicationName: log.medicationName,
                  scheduledTime: next,
                  takenAt: now,
                  source: MedicationLogSource.appleHealth,
                ),
              ],
            ),
          );
          await notifier.loadTodayLogs();
          await settle();
          expect(rings(1), isEmpty);
        });
      });
    });
  }

  group('aviso que já chegou na Central', () {
    late Medication m;

    setUp(() async {
      await boot(TargetPlatform.android);
      m = med('a', times: ['00:00']);
      await saveAll([m]);
      await service.syncAll([m], l10n);
    });

    test('sai quando a dose é marcada e a semana continua', () async {
      final week = device.pending.keys.toSet();
      final aviso = todays();
      device.delivered.add(aviso.id);
      final log = (await repo.getLogsForDate(DateTime.now())).single;

      await repo.markAsTaken(log.id, DateTime.now());
      await service.cancelSnooze(log.id);
      expect(device.delivered, isEmpty);

      await service.syncIfNeeded([m], l10n, prompt: false);
      expect(device.pending.keys.toSet(), week);
    });

    test('aviso único sem resposta fica até a dose ser marcada', () async {
      final now = DateTime.now();
      final id = doseWeekNotificationId(
        medicationId: 'a',
        time: '00:00',
        weekday: now.weekday,
        week: 1,
      );
      // Semana passada a dose saiu antes da hora; o aviso único tocou hoje.
      final raw =
          jsonDecode(prefs.getString('noa_med_reminder_schedule_v1')!)
              as Map<String, dynamic>;
      raw['ids'] = [...raw['ids'] as List, id];
      raw['signature'] = '${raw['signature']}#antes';
      await prefs.setString('noa_med_reminder_schedule_v1', jsonEncode(raw));
      device.delivered.add(id);

      await service.syncIfNeeded([m], l10n, prompt: false);
      expect(device.delivered, {id});

      final log = (await repo.getLogsForDate(now)).single;
      await repo.markAsTaken(log.id, now);
      await service.cancelSnooze(log.id);
      expect(device.delivered, isEmpty);
    });

    test('alarme adiado no botão sobrevive até o toque ser aplicado', () async {
      await boot(TargetPlatform.iOS);
      device.alarmStatus = 'authorized';
      await saveAll([m]);
      await service.syncAll([m], l10n);
      expect(device.alarmRefsKept, {'a|00:00'});

      final log = (await repo.getLogsForDate(DateTime.now())).single;
      await repo.markAsTaken(log.id, DateTime.now());
      await service.syncAll([m], l10n);
      expect(device.alarmRefsKept, isEmpty);
    });
  });

  group('sem permissão', () {
    test('Android: negar tudo ainda agenda, no modo sem hora exata', () async {
      await boot(TargetPlatform.android);
      device
        ..notificationsGranted = false
        ..exactAlarms = false;
      await service.syncAll([med('a')], l10n);

      expect(device.pending, hasLength(7));
      expect(device.android.map((d) => d['scheduleMode']).toSet(), {
        AndroidScheduleMode.inexactAllowWhileIdle.name,
      });

      // O pedido de alarme exato abre uma tela do sistema: só uma vez.
      await service.syncAll([med('a'), med('b')], l10n);
      expect(device.count('requestExactAlarmsPermission'), 1);
    });

    test('Android: outro pedido aberto não deixa a dose sem aviso', () async {
      await boot(TargetPlatform.android);
      device
        ..exactAlarms = false
        ..permissionBusy = true;

      await service.syncAll([med('a')], l10n);

      expect(device.pending, hasLength(7));
    });

    test('iPhone: negar não derruba o agendamento', () async {
      await boot(TargetPlatform.iOS);
      device.notificationsGranted = false;
      await service.syncAll([med('a')], l10n);

      expect(device.pending, hasLength(7));
    });
  });
}

const _week = Duration(days: 7);

String _hhmm(DateTime at) =>
    '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';

/// [at] é [minutes] depois de [from], com folga para o relógio do teste. O
/// plugin corta os segundos quebrados.
void _expectIn(DateTime at, DateTime from, int minutes) {
  final target = from.add(Duration(minutes: minutes));
  expect(at.difference(target).inSeconds.abs(), lessThanOrEqualTo(30));
}

/// A hora de relógio de [at], sem fuso, como a do registro da dose.
DateTime _wall(DateTime at) =>
    DateTime(at.year, at.month, at.day, at.hour, at.minute);

/// Aviso guardado no sistema simulado.
class _Scheduled {
  _Scheduled(Map<Object?, Object?> args)
    : id = args['id']! as int,
      payload = args['payload']! as String,
      at = DateTime.parse(args['scheduledDateTime']! as String),
      zone = args['timeZoneName']! as String,
      weekly =
          args['matchDateTimeComponents'] ==
          DateTimeComponents.dayOfWeekAndTime.index,
      details = args['platformSpecifics']! as Map<Object?, Object?>;

  final int id;
  final String payload;
  final DateTime at;
  final String zone;
  final bool weekly;
  final Map<Object?, Object?> details;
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
  final alarms = <String, List<Map<Object?, Object?>>>{};
  Set<Object?> alarmRefsKept = const {};

  /// Avisos que já chegaram e estão na Central.
  final delivered = <int>{};
  final calls = <MethodCall>[];

  bool notificationsGranted = true;
  bool exactAlarms = true;

  /// Outro pedido de permissão já está na tela: o plugin devolve erro.
  bool permissionBusy = false;
  String alarmStatus = 'unsupported';
  String alarmAnswer = 'denied';

  Iterable<Map<Object?, Object?>> get android =>
      pending.values.map((n) => n.details);

  Set<String> get medicationsPending => {
    for (final n in pending.values)
      ReminderPayload.decode(n.payload)!.medicationId,
  };

  /// Tudo o que avisa entre [from] e [to]: notificação e alarme do sistema.
  ///
  /// O aviso semanal vale pelo dia da semana e pela hora. iOS e Android
  /// ignoram a data do primeiro toque, e o aparelho simulado também.
  Set<DateTime> rings(DateTime from, DateTime to) {
    final all = <DateTime>{};
    void weekly(Iterable<int> weekdays, int hour, int minute) {
      for (var d = 0; ; d++) {
        final at = DateTime(from.year, from.month, from.day + d, hour, minute);
        if (!at.isBefore(to)) return;
        if (at.isAfter(from) && weekdays.contains(at.weekday)) all.add(at);
      }
    }

    void once(DateTime at) {
      if (at.isAfter(from) && at.isBefore(to)) all.add(at);
    }

    for (final n in pending.values) {
      n.weekly ? weekly([n.at.weekday], n.at.hour, n.at.minute) : once(n.at);
    }
    for (final a in alarms.values.expand((list) => list)) {
      final ms = a['atMs'] as int?;
      ms != null
          ? once(_wall(tz.TZDateTime.fromMillisecondsSinceEpoch(tz.local, ms)))
          : weekly(
              (a['weekdays']! as List).cast<int>(),
              a['hour']! as int,
              a['minute']! as int,
            );
    }
    return all;
  }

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
        final id = args is Map ? args['id'] : args;
        pending.remove(id);
        delivered.remove(id);
        return null;
      case 'getActiveNotifications':
        return [
          for (final id in delivered) <String, Object?>{'id': id},
        ];
      case 'canScheduleExactNotifications':
        return exactAlarms;
      case 'requestNotificationsPermission':
      case 'requestPermissions':
      case 'requestFullScreenIntentPermission':
        if (permissionBusy) throw _busy;
        return notificationsGranted;
      case 'requestExactAlarmsPermission':
        if (permissionBusy) throw _busy;
        return exactAlarms;
    }
    return null;
  }

  Future<Object?> _onAlarm(MethodCall call) async {
    final args = call.arguments;
    switch (call.method) {
      case 'status':
        return alarmStatus;
      case 'requestAuthorization':
        return alarmStatus = alarmAnswer;
      case 'replace':
        final list = ((args as Map)['alarms'] as List)
            .cast<Map<Object?, Object?>>();
        alarmRefsKept = (args['activeRefs'] as List).toSet();
        // Sem autorização, o iOS não agenda nada.
        alarms[args['group'] as String] = alarmStatus == 'authorized'
            ? list
            : const [];
        return list.length;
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
