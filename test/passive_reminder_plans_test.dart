import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:noa/core/notifications/passive_reminder_scheduler.dart';
import 'package:noa/core/notifications/reminder_level.dart';
import 'package:noa/core/notifications/reminder_notification_bus.dart';
import 'package:noa/features/check_in_reminders/domain/check_in_reminder_settings.dart';
import 'package:noa/features/check_in_reminders/service/check_in_reminder_service.dart';
import 'package:noa/features/therapist_export/domain/appointment_schedule.dart';
import 'package:noa/features/therapist_export/domain/care_contact.dart';
import 'package:noa/features/therapist_export/service/appointment_reminder_service.dart';
import 'package:noa/l10n/app_localizations.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('pt'));
  setUpAll(() => initializeDateFormatting('pt'));

  group('planAppointmentReminders', () {
    final therapist = CareContact(
      id: 'ana',
      role: CareContactRole.therapist,
      displayName: 'Ana',
      phone: '',
      updatedAt: DateTime(2026, 11, 1),
      nextAppointment: DateTime(2026, 11, 2, 14),
      appointmentRepeat: AppointmentRepeat.weekly,
    );
    final exam = CareContact(
      id: 'rm',
      role: CareContactRole.other,
      displayName: 'Ressonância',
      phone: '',
      updatedAt: DateTime(2026, 11, 1),
      nextAppointment: DateTime(2026, 12, 10, 7, 30),
    );

    test('junta os avisos de todos os contatos em ordem de hora', () {
      final plan = planAppointmentReminders(
        [exam, therapist],
        l10n,
        DateTime(2026, 12, 6, 10),
      );
      expect(plan.map((r) => r.when), [
        DateTime(2026, 12, 7, 13, 45),
        DateTime(2026, 12, 9, 7, 30),
        DateTime(2026, 12, 10, 7),
        DateTime(2026, 12, 14, 13, 45),
      ]);
    });

    test('texto da véspera e do dia trazem nome e hora', () {
      final plan = planAppointmentReminders(
        [exam],
        l10n,
        DateTime(2026, 12, 6),
      );
      expect(plan.first.title, contains('Ressonância'));
      expect(plan.first.title, startsWith('Consulta amanhã'));
      expect(plan.first.body, contains('07:30'));
      expect(plan.last.title, contains('07:30'));
      expect(plan.last.body, contains('30 min'));
    });

    test('payload abre a Pasta clínica e o nível segue o contato', () {
      final plan = planAppointmentReminders(
        [
          exam.copyWith(
            appointmentReminder: const AppointmentReminder(
              dayBefore: false,
              minutesBefore: 60,
              level: ReminderLevel.alarm,
            ),
          ),
        ],
        l10n,
        DateTime(2026, 12, 6),
      );
      expect(plan, hasLength(1));
      expect(plan.single.level, ReminderLevel.alarm);
      final payload = jsonDecode(plan.single.payload) as Map;
      expect(payload['kind'], appointmentReminderKind);
      expect(payload['contactId'], 'rm');
    });

    test('contato sem data não gera aviso', () {
      final plan = planAppointmentReminders(
        [exam.copyWith(clearNextAppointment: true)],
        l10n,
        DateTime(2026, 12, 6),
      );
      expect(plan, isEmpty);
    });
  });

  group('planCheckInReminders', () {
    const settings = CheckInReminderSettings(
      enabled: true,
      fixedTimes: ['12:30'],
      randomPerDay: 0,
    );

    test('três dias, só os horários que ainda não passaram', () {
      final plan = planCheckInReminders(
        settings,
        l10n,
        DateTime(2026, 12, 7, 13),
      );
      // Sem ritmo no Perfil, o fechamento chega às 22:30 (dormir às 23:00).
      expect(plan.map((r) => r.when), [
        DateTime(2026, 12, 7, 22, 30),
        DateTime(2026, 12, 8, 12, 30),
        DateTime(2026, 12, 8, 22, 30),
        DateTime(2026, 12, 9, 12, 30),
        DateTime(2026, 12, 9, 22, 30),
      ]);
      expect(
        plan.every((r) => jsonDecode(r.payload)['kind'] == checkInReminderKind),
        isTrue,
      );
    });

    test('desligado não planeja nada', () {
      expect(
        planCheckInReminders(
          settings.copyWith(enabled: false),
          l10n,
          DateTime(2026, 12, 7),
        ),
        isEmpty,
      );
    });
  });

  group('lembrete depois de um check-in', () {
    const settings = CheckInReminderSettings(
      enabled: true,
      fixedTimes: ['12:30', '19:30'],
      randomPerDay: 0,
    );
    final noon = DateTime(2026, 12, 7, 12, 30);
    final evening = DateTime(2026, 12, 7, 19, 30);
    final closing = DateTime(2026, 12, 7, 22, 30);

    /// Avisos de 7/12, planejados logo depois do check-in das [hour]:[minute].
    List<DateTime> todayAfter(int hour, int minute) {
      final at = DateTime(2026, 12, 7, hour, minute);
      return [
        for (final r in planCheckInReminders(
          settings,
          l10n,
          at.add(const Duration(seconds: 5)),
          lastCheckIn: at,
        ))
          if (r.when.day == 7) r.when,
      ];
    }

    test('check-in às 11:30 ou às 12:10 pula o das 12:30', () {
      expect(todayAfter(11, 30), [evening, closing]);
      expect(todayAfter(12, 10), [evening, closing]);
    });

    test('com 90 minutos ou mais de distância, o aviso fica', () {
      expect(todayAfter(10, 59), [noon, evening, closing]);
      expect(todayAfter(11, 0), [noon, evening, closing]);
      expect(todayAfter(11, 1), [evening, closing]);
    });

    test('o fechamento do dia nunca é pulado', () {
      expect(todayAfter(22, 10), [closing]);

      // "Ao acordar" também: quem fez check-in às 07:00 ainda fecha ontem.
      final morning = planCheckInReminders(
        settings.copyWith(closingPreset: DayClosingPreset.onWaking),
        l10n,
        DateTime(2026, 12, 7, 7, 1),
        wakeTime: '07:00',
        lastCheckIn: DateTime(2026, 12, 7, 7),
      );
      expect(morning.first.when, DateTime(2026, 12, 7, 7, 30));
      expect(
        closingDayFromPayload(morning.first.payload),
        DateTime(2026, 12, 6),
      );
    });

    test('sorteado também é pulado', () {
      final random = settings.copyWith(fixedTimes: const [], randomPerDay: 3);
      final now = DateTime(2026, 12, 7, 6);
      final before = planCheckInReminders(random, l10n, now);
      final first = before.first.when;

      final after = planCheckInReminders(
        random,
        l10n,
        first.subtract(const Duration(minutes: 20)),
        lastCheckIn: first.subtract(const Duration(minutes: 20)),
      );

      expect(after.map((r) => r.when), isNot(contains(first)));
      // Os outros horários do sorteio e os textos não mudam.
      expect(
        after.map((r) => (r.when, r.title)),
        before.skip(1).map((r) => (r.when, r.title)),
      );
    });

    test('check-in de ontem não mexe nos avisos de hoje', () {
      final now = DateTime(2026, 12, 7, 8);
      final without = planCheckInReminders(settings, l10n, now);
      final withYesterday = planCheckInReminders(
        settings,
        l10n,
        now,
        lastCheckIn: DateTime(2026, 12, 6, 12, 10),
      );

      expect(withYesterday.map((r) => r.key), without.map((r) => r.key));
      expect(withYesterday.first.when, noon);
    });

    test('uma vez por dia continua com um fechamento por dia', () {
      final plan = planCheckInReminders(
        settings.copyWith(mode: CheckInReminderMode.oncePerDay),
        l10n,
        DateTime(2026, 12, 7, 22),
        lastCheckIn: DateTime(2026, 12, 7, 21, 58),
      );

      expect(plan.map((r) => r.when), [
        closing,
        DateTime(2026, 12, 8, 22, 30),
        DateTime(2026, 12, 9, 22, 30),
      ]);
    });

    test('check-in no futuro (relógio mudado) é ignorado', () {
      final plan = planCheckInReminders(
        settings,
        l10n,
        DateTime(2026, 12, 7, 12),
        lastCheckIn: DateTime(2026, 12, 7, 12, 20),
      );

      expect(plan.first.when, noon);
    });
  });

  test('id do aviso é estável e positivo para a mesma chave', () {
    final a = passiveReminderId('checkin|2026-12-08T12:30:00.000');
    final b = passiveReminderId('checkin|2026-12-08T12:30:00.000');
    final c = passiveReminderId('checkin|2026-12-09T12:30:00.000');
    expect(a, b);
    expect(a, isNot(c));
    expect(a, greaterThan(0));
  });
}
