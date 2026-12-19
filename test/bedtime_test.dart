import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/notifications/reminder_level.dart';
import 'package:noa/core/notifications/reminder_notification_bus.dart';
import 'package:noa/features/bedtime/domain/bedtime.dart';
import 'package:noa/features/bedtime/service/bedtime_reminder_service.dart';
import 'package:noa/features/medications/domain/medication.dart';
import 'package:noa/l10n/app_localizations.dart';

/// Preparo para dormir e remédio de dormir (docs/DIA_E_SONO.md, 2.6).
void main() {
  final l10n = lookupAppLocalizations(const Locale('pt'));

  group('BedtimeSettings', () {
    test('JSON vazio lê desligado, 60 min e Notificação', () {
      final s = BedtimeSettings.fromMap(const {});
      expect(s.enabled, isFalse);
      expect(s.leadMinutes, 60);
      expect(s.level, ReminderLevel.notification);
    });

    test('ida e volta; antecedência fora da lista volta ao padrão', () {
      const s = BedtimeSettings(
        enabled: true,
        leadMinutes: 90,
        level: ReminderLevel.alarm,
      );
      final back = BedtimeSettings.fromMap(s.toMap());
      expect(back.enabled, isTrue);
      expect(back.leadMinutes, 90);
      expect(back.level, ReminderLevel.alarm);
      expect(
        BedtimeSettings.fromMap(const {'leadMinutes': 17}).leadMinutes,
        60,
      );
    });
  });

  group('hora de dormir do dia do Lumen', () {
    final day = DateTime(2026, 12, 10);

    test('23:00 é no próprio dia; 01:00 é na madrugada seguinte', () {
      expect(plannedBedtime(day, '23:00'), DateTime(2026, 12, 10, 23));
      expect(plannedBedtime(day, '01:00'), DateTime(2026, 12, 11, 1));
      expect(plannedBedtime(day, null), isNull);
      expect(plannedBedtime(day, '25:00'), isNull);
    });

    test('o preparo começa a antecedência antes', () {
      expect(windDownStart(day, '23:00', 60), DateTime(2026, 12, 10, 22));
      expect(windDownStart(day, '00:30', 45), DateTime(2026, 12, 10, 23, 45));
    });

    test('bloco do Dia aparece do começo do preparo em diante', () {
      bool show(DateTime now) => showWindDown(
        now: now,
        today: day,
        sleepTime: '23:00',
        leadMinutes: 60,
      );
      expect(show(DateTime(2026, 12, 10, 21, 59)), isFalse);
      expect(show(DateTime(2026, 12, 10, 22)), isTrue);
      // Ainda acordado depois da meia-noite: o dia do Lumen é o mesmo.
      expect(show(DateTime(2026, 12, 11, 1, 30)), isTrue);
      expect(
        showWindDown(
          now: DateTime(2026, 12, 10, 23),
          today: day,
          sleepTime: null,
          leadMinutes: 60,
        ),
        isFalse,
      );
    });
  });

  group('lista do preparo', () {
    test('marca, desmarca e zera no dia seguinte', () {
      final day = DateTime(2026, 12, 10);
      var state = WindDownState(day: day).toggle(WindDownItem.dimLights);
      expect(state.checked, {WindDownItem.dimLights});
      state = state.toggle(WindDownItem.dimLights);
      expect(state.checked, isEmpty);

      state = state.toggle(WindDownItem.alarmSet);
      final back = WindDownState.fromMap(
        jsonDecode(jsonEncode(state.toMap())) as Map<String, dynamic>,
      )!;
      expect(back.checked, {WindDownItem.alarmSet});
      expect(back.forDay(DateTime(2026, 12, 11)).checked, isEmpty);
      expect(back.forDay(day).checked, {WindDownItem.alarmSet});
    });
  });

  group('aviso de início do preparo', () {
    const on = BedtimeSettings(enabled: true);

    test('desligado ou sem hora de dormir: nenhum aviso', () {
      final now = DateTime(2026, 12, 10, 9);
      expect(
        planBedtimeReminders(
          const BedtimeSettings(),
          l10n,
          now,
          sleepTime: '23:00',
        ),
        isEmpty,
      );
      expect(planBedtimeReminders(on, l10n, now), isEmpty);
    });

    test('três dias, uma hora antes, abrindo o Dia', () {
      final plan = planBedtimeReminders(
        on,
        l10n,
        DateTime(2026, 12, 10, 9),
        sleepTime: '23:00',
      );
      expect(plan.map((r) => r.when), [
        DateTime(2026, 12, 10, 22),
        DateTime(2026, 12, 11, 22),
        DateTime(2026, 12, 12, 22),
      ]);
      expect(plan.first.key, 'bedtime|2026-12-10');
      expect(plan.first.title, l10n.bedtimeReminderTitle);
      expect(plan.first.body, l10n.bedtimeReminderBody(60));
      expect(
        (jsonDecode(plan.first.payload) as Map)['kind'],
        bedtimeReminderKind,
      );
    });

    test('preparo de hoje já começou: só os próximos dias', () {
      final plan = planBedtimeReminders(
        on,
        l10n,
        DateTime(2026, 12, 10, 22, 30),
        sleepTime: '23:00',
      );
      expect(plan.first.when, DateTime(2026, 12, 11, 22));
      expect(plan, hasLength(2));
    });
  });

  group('hora real contra a planejada', () {
    test('dormir à 01:00 conta na noite anterior', () {
      final night = bedtimeNightFor(DateTime(2026, 12, 11, 1), '23:00')!;
      expect(night.planned, DateTime(2026, 12, 10, 23));
      expect(night.minutesLate, 120);
      expect(night.onPlan, isFalse);
    });

    test('até 30 min para cada lado conta como no horário', () {
      expect(
        bedtimeNightFor(DateTime(2026, 12, 10, 23, 25), '23:00')!.onPlan,
        isTrue,
      );
      expect(
        bedtimeNightFor(DateTime(2026, 12, 10, 22, 31), '23:00')!.onPlan,
        isTrue,
      );
      expect(
        bedtimeNightFor(DateTime(2026, 12, 10, 22, 20), '23:00')!.onPlan,
        isFalse,
      );
    });

    test('hora de dormir depois da meia-noite', () {
      final night = bedtimeNightFor(DateTime(2026, 12, 11, 0, 50), '00:30')!;
      expect(night.planned, DateTime(2026, 12, 11, 0, 30));
      expect(night.onPlan, isTrue);
    });

    test('semana: só as noites dos últimos 7 dias, em ordem', () {
      final nights = bedtimeNights(
        onsets: [
          DateTime(2026, 12, 11, 0, 40), // noite de 10
          DateTime(2026, 12, 9, 23, 5), // noite de 9
          DateTime(2026, 12, 2, 23), // fora da semana
        ],
        sleepTime: '23:00',
        today: DateTime(2026, 12, 11, 9),
      );
      expect(nights.map((n) => n.planned), [
        DateTime(2026, 12, 9, 23),
        DateTime(2026, 12, 10, 23),
      ]);
      expect(nights.where((n) => n.onPlan), hasLength(1));
      expect(
        bedtimeNights(
          onsets: [DateTime(2026, 12, 10, 23)],
          sleepTime: null,
          today: DateTime(2026, 12, 11),
        ),
        isEmpty,
      );
    });
  });

  group('remédio que segue a hora de dormir', () {
    Medication med({int? offset, List<String> times = const ['22:00']}) =>
        Medication(
          id: 'm',
          name: 'Melatonina',
          dosage: '3 mg',
          scheduledTimes: times,
          bedtimeOffsetMinutes: offset,
        );

    test('campo opcional: JSON antigo lê horário fixo', () {
      final old = med().toMap()..remove('bedtimeOffsetMinutes');
      expect(old.containsKey('bedtimeOffsetMinutes'), isFalse);
      expect(Medication.fromMap(old).followsBedtime, isFalse);
      final back = Medication.fromMap(med(offset: 60).toMap());
      expect(back.bedtimeOffsetMinutes, 60);
      expect(back.copyWith(clearBedtimeOffset: true).followsBedtime, isFalse);
    });

    test('horário da dose a partir da hora de dormir', () {
      expect(bedtimeDoseTime('23:00', 60), '22:00');
      expect(bedtimeDoseTime('00:30', 60), '23:30');
      expect(bedtimeDoseTime('23:00', 0), '23:00');
      expect(bedtimeDoseTime(null, 30), isNull);
    });

    test('hora de dormir mudou: só quem segue e mudou volta', () {
      final follows = med(offset: 60);
      final alreadyRight = med(offset: 0, times: ['23:30']);
      final fixed = med(times: ['21:00']);
      final changed = realignToBedtime([follows, alreadyRight, fixed], '23:30');
      expect(changed, hasLength(1));
      expect(changed.single.scheduledTimes, ['22:30']);
      expect(realignToBedtime([follows], null), isEmpty);
    });
  });
}
