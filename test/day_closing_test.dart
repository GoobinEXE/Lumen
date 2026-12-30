import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/notifications/reminder_notification_bus.dart';
import 'package:noa/features/check_in_reminders/domain/check_in_reminder_settings.dart';
import 'package:noa/features/check_in_reminders/service/check_in_reminder_service.dart';
import 'package:noa/features/routine_mood/domain/day_closing.dart';
import 'package:noa/features/routine_mood/domain/mood_entry.dart';
import 'package:noa/l10n/app_localizations.dart';

/// Modos de lembrete e check-in de fechamento (docs/DIA_E_SONO.md, 2.5).
void main() {
  final l10n = lookupAppLocalizations(const Locale('pt'));
  final day = DateTime(2026, 12, 10);
  const on = CheckInReminderSettings(enabled: true);

  MoodEntry entry(
    String id,
    DateTime at, {
    required DateTime day,
    bool closing = false,
  }) => MoodEntry(
    id: id,
    timestamp: at,
    valence: 3,
    energy: EnergyLevel.balanced,
    focus: FocusState.focused,
    assignedDay: day,
    isDayClosing: closing,
  );

  group('ajustes', () {
    test(
      'JSON de antes dos modos lê ao longo do dia e fechar antes de dormir',
      () {
        final old = CheckInReminderSettings.fromMap({
          'enabled': true,
          'fixedTimes': ['12:30'],
          'randomPerDay': 1,
        });

        expect(old.mode, CheckInReminderMode.throughoutDay);
        expect(old.closingPreset, DayClosingPreset.beforeBed);
        expect(old.closingTime, CheckInReminderSettings.defaultClosingTime);
      },
    );

    test('modo e fechamento voltam iguais do JSON', () {
      const settings = CheckInReminderSettings(
        enabled: true,
        mode: CheckInReminderMode.oncePerDay,
        closingPreset: DayClosingPreset.custom,
        closingTime: '22:15',
      );
      final back = CheckInReminderSettings.fromMap(settings.toMap());

      expect(back.mode, CheckInReminderMode.oncePerDay);
      expect(back.closingPreset, DayClosingPreset.custom);
      expect(back.closingTime, '22:15');
      expect(
        CheckInReminderSettings.fromMap({'closingTime': '25:00'}).closingTime,
        CheckInReminderSettings.defaultClosingTime,
      );
    });

    test('uma vez por dia não tem horário ao longo do dia', () {
      expect(
        checkInReminderTimes(
          settings: on.copyWith(mode: CheckInReminderMode.oncePerDay),
          day: day,
        ),
        isEmpty,
      );
    });
  });

  group('hora do fechamento', () {
    DateTime at(
      DayClosingPreset preset, {
      String? wake,
      String? sleep,
      String closingTime = '21:30',
    }) => dayClosingReminderAt(
      settings: on.copyWith(closingPreset: preset, closingTime: closingTime),
      day: day,
      wakeTime: wake,
      sleepTime: sleep,
    );

    test('antes de dormir: 30 min antes da hora do Perfil', () {
      expect(
        at(DayClosingPreset.beforeBed, sleep: '23:30'),
        DateTime(2026, 12, 10, 23),
      );
      expect(at(DayClosingPreset.beforeBed), DateTime(2026, 12, 10, 22, 30));
    });

    test('dormir à 01:00 leva o aviso para 00:30, ainda do mesmo dia', () {
      expect(
        at(DayClosingPreset.beforeBed, sleep: '01:00'),
        DateTime(2026, 12, 11, 0, 30),
      );
    });

    test('ao acordar: 30 min depois de acordar, na manhã seguinte', () {
      expect(
        at(DayClosingPreset.onWaking, wake: '06:45'),
        DateTime(2026, 12, 11, 7, 15),
      );
      expect(
        closingIsNextMorning(
          on.copyWith(closingPreset: DayClosingPreset.onWaking),
        ),
        isTrue,
      );
    });

    test('depois do jantar e horário escolhido', () {
      expect(at(DayClosingPreset.afterDinner), DateTime(2026, 12, 10, 20, 30));
      expect(
        at(DayClosingPreset.custom, closingTime: '22:10'),
        DateTime(2026, 12, 10, 22, 10),
      );
      // Antes do meio-dia fecha o dia anterior.
      expect(
        at(DayClosingPreset.custom, closingTime: '08:00'),
        DateTime(2026, 12, 11, 8),
      );
      expect(
        closingIsNextMorning(
          on.copyWith(
            closingPreset: DayClosingPreset.custom,
            closingTime: '08:00',
          ),
        ),
        isTrue,
      );
    });
  });

  group('planejamento dos avisos', () {
    test('o fechamento é o último aviso da noite', () {
      final plan = planCheckInReminders(
        on.copyWith(fixedTimes: ['12:30', '23:00'], randomPerDay: 0),
        l10n,
        DateTime(2026, 12, 10, 13),
        sleepTime: '23:30',
      );
      final today = plan.where(
        (r) => r.when.isBefore(DateTime(2026, 12, 11, 5)),
      );

      expect(today.map((r) => r.when), [DateTime(2026, 12, 10, 23)]);
      expect(
        closingDayFromPayload(today.single.payload),
        DateTime(2026, 12, 10),
      );
      expect(today.single.title, l10n.dayClosingReminderTitle);
    });

    test('dia já fechado não recebe aviso', () {
      final plan = planCheckInReminders(
        on.copyWith(fixedTimes: ['20:00'], randomPerDay: 0),
        l10n,
        DateTime(2026, 12, 10, 13),
        closedDays: {DateTime(2026, 12, 10)},
      );

      expect(
        plan.where((r) => r.when.isBefore(DateTime(2026, 12, 11))),
        isEmpty,
      );
    });

    test('uma vez por dia agenda só o fechamento', () {
      final plan = planCheckInReminders(
        on.copyWith(mode: CheckInReminderMode.oncePerDay),
        l10n,
        DateTime(2026, 12, 10, 13),
      );

      expect(plan, hasLength(3));
      expect(
        plan.every((r) => closingDayFromPayload(r.payload) != null),
        isTrue,
      );
    });

    test('ao acordar, o aviso de hoje cedo fecha o dia anterior', () {
      final plan = planCheckInReminders(
        on.copyWith(
          mode: CheckInReminderMode.oncePerDay,
          closingPreset: DayClosingPreset.onWaking,
        ),
        l10n,
        DateTime(2026, 12, 10, 6),
        wakeTime: '07:00',
      );

      expect(plan.first.when, DateTime(2026, 12, 10, 7, 30));
      expect(closingDayFromPayload(plan.first.payload), DateTime(2026, 12, 9));
      expect(plan.first.title, l10n.dayClosingReminderMorningTitle);
    });

    test('lembrete comum não leva dia de fechamento', () {
      final plan = planCheckInReminders(
        on.copyWith(fixedTimes: ['15:00'], randomPerDay: 0),
        l10n,
        DateTime(2026, 12, 10, 13),
      );
      final common = plan.firstWhere((r) => r.when.hour == 15);

      expect(jsonDecode(common.payload)['kind'], checkInReminderKind);
      expect(closingDayFromPayload(common.payload), isNull);
    });
  });

  group('linha de fechamento no Dia', () {
    test('à tarde não oferece nada', () {
      expect(
        dayClosingOffer(
          now: DateTime(2026, 12, 10, 15),
          today: day,
          entries: const [],
        ),
        isNull,
      );
    });

    test('à noite e de madrugada oferece fechar o dia', () {
      for (final now in [
        DateTime(2026, 12, 10, 18),
        DateTime(2026, 12, 11, 1, 40),
      ]) {
        final offer = dayClosingOffer(now: now, today: day, entries: const []);
        expect(offer?.kind, DayClosingOfferKind.closeToday);
        expect(offer?.day, day);
      }
    });

    test('quem dorme cedo vê a linha 3 h antes', () {
      expect(dayClosingFromMinutes('20:30'), 17 * 60 + 30);
      expect(dayClosingFromMinutes('23:00'), 18 * 60);
      expect(dayClosingFromMinutes('01:00'), 18 * 60);
    });

    test('dia fechado mostra a hora do fechamento', () {
      final offer = dayClosingOffer(
        now: DateTime(2026, 12, 10, 23),
        today: day,
        entries: [
          entry('c', DateTime(2026, 12, 10, 22, 40), day: day, closing: true),
        ],
      );

      expect(offer?.kind, DayClosingOfferKind.closed);
      expect(offer?.closedAt, DateTime(2026, 12, 10, 22, 40));
    });

    test('de manhã, ontem com check-in e sem fechamento', () {
      final yesterday = DateTime(2026, 12, 9);
      final offer = dayClosingOffer(
        now: DateTime(2026, 12, 10, 9),
        today: day,
        entries: [entry('a', DateTime(2026, 12, 9, 15), day: yesterday)],
      );

      expect(offer?.kind, DayClosingOfferKind.closeYesterday);
      expect(offer?.day, yesterday);
    });

    test('de manhã, ontem já fechado ou sem registro não aparece', () {
      final yesterday = DateTime(2026, 12, 9);
      expect(
        dayClosingOffer(
          now: DateTime(2026, 12, 10, 9),
          today: day,
          entries: [
            entry('a', DateTime(2026, 12, 9, 15), day: yesterday),
            entry(
              'b',
              DateTime(2026, 12, 9, 23),
              day: yesterday,
              closing: true,
            ),
          ],
        ),
        isNull,
      );
      expect(
        dayClosingOffer(
          now: DateTime(2026, 12, 10, 9),
          today: day,
          entries: const [],
        ),
        isNull,
      );
    });

    test('quem fecha de manhã vê "Fechar ontem" mesmo sem check-in', () {
      final offer = dayClosingOffer(
        now: DateTime(2026, 12, 10, 8),
        today: day,
        entries: const [],
        offerYesterdayAlways: true,
      );

      expect(offer?.kind, DayClosingOfferKind.closeYesterday);
    });
  });
}
