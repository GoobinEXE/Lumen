import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/notifications/reminder_level.dart';
import 'package:noa/features/therapist_export/domain/appointment_schedule.dart';
import 'package:noa/features/therapist_export/domain/care_contact.dart';

void main() {
  // Segunda-feira, 2 de novembro de 2026, 14:00.
  final monday = DateTime(2026, 11, 2, 14);

  group('appointmentOccurrences', () {
    test('avulsa: só a data marcada, e nada depois que passa', () {
      expect(
        appointmentOccurrences(
          anchor: monday,
          repeat: AppointmentRepeat.none,
          now: DateTime(2026, 11, 1),
        ),
        [monday],
      );
      expect(
        appointmentOccurrences(
          anchor: monday,
          repeat: AppointmentRepeat.none,
          now: DateTime(2026, 11, 3),
        ),
        isEmpty,
      );
    });

    test('semanal segue toda segunda no mesmo horário', () {
      final next = appointmentOccurrences(
        anchor: monday,
        repeat: AppointmentRepeat.weekly,
        now: DateTime(2026, 12, 6, 10),
      );
      expect(next, [DateTime(2026, 12, 7, 14), DateTime(2026, 12, 14, 14)]);
    });

    test(
      'semanal no dia da consulta, depois do horário, pula para a outra',
      () {
        final next = appointmentOccurrences(
          anchor: monday,
          repeat: AppointmentRepeat.weekly,
          now: DateTime(2026, 12, 7, 15),
          count: 1,
        );
        expect(next, [DateTime(2026, 12, 14, 14)]);
      },
    );

    test('quinzenal conta de 14 em 14 dias a partir da primeira', () {
      final next = appointmentOccurrences(
        anchor: monday,
        repeat: AppointmentRepeat.biweekly,
        now: DateTime(2026, 11, 10),
      );
      expect(next, [DateTime(2026, 11, 16, 14), DateTime(2026, 11, 30, 14)]);
    });

    test('diária cai no mesmo dia quando ainda não passou', () {
      final next = appointmentOccurrences(
        anchor: DateTime(2026, 11, 2, 8),
        repeat: AppointmentRepeat.daily,
        now: DateTime(2026, 11, 20, 7),
        count: 1,
      );
      expect(next, [DateTime(2026, 11, 20, 8)]);
    });

    test('mensal no dia 31 cai no último dia do mês curto', () {
      final next = appointmentOccurrences(
        anchor: DateTime(2026, 1, 31, 9),
        repeat: AppointmentRepeat.monthly,
        now: DateTime(2026, 2, 1),
        count: 3,
      );
      expect(next, [
        DateTime(2026, 2, 28, 9),
        DateTime(2026, 3, 31, 9),
        DateTime(2026, 4, 30, 9),
      ]);
    });
  });

  group('appointmentAlerts', () {
    test('avulsa avisa na véspera e meia hora antes', () {
      final exam = DateTime(2026, 12, 10, 7, 30);
      final alerts = appointmentAlerts(
        anchor: exam,
        repeat: AppointmentRepeat.none,
        reminder: AppointmentReminder.oneOff,
        now: DateTime(2026, 12, 6),
      );
      expect(alerts.map((a) => a.kind), [
        AppointmentAlertKind.dayBefore,
        AppointmentAlertKind.sameDay,
      ]);
      expect(alerts.map((a) => a.fireAt), [
        DateTime(2026, 12, 9, 7, 30),
        DateTime(2026, 12, 10, 7),
      ]);
    });

    test('fixa avisa 15 min antes das duas próximas, sem véspera', () {
      final alerts = appointmentAlerts(
        anchor: monday,
        repeat: AppointmentRepeat.weekly,
        reminder: AppointmentReminder.recurring,
        now: DateTime(2026, 12, 6, 10),
      );
      expect(alerts.map((a) => a.fireAt), [
        DateTime(2026, 12, 7, 13, 45),
        DateTime(2026, 12, 14, 13, 45),
      ]);
      expect(
        alerts.every((a) => a.kind == AppointmentAlertKind.sameDay),
        isTrue,
      );
    });

    test('aviso que já passou fica de fora', () {
      final alerts = appointmentAlerts(
        anchor: DateTime(2026, 12, 6, 15),
        repeat: AppointmentRepeat.none,
        reminder: AppointmentReminder.oneOff,
        now: DateTime(2026, 12, 6, 10),
      );
      expect(alerts.map((a) => a.fireAt), [DateTime(2026, 12, 6, 14, 30)]);
    });

    test('sem véspera nem antecedência, nenhum aviso', () {
      final alerts = appointmentAlerts(
        anchor: monday,
        repeat: AppointmentRepeat.weekly,
        reminder: const AppointmentReminder(
          dayBefore: false,
          minutesBefore: 0,
          level: ReminderLevel.notification,
        ),
        now: DateTime(2026, 11, 1),
      );
      expect(alerts, isEmpty);
    });
  });

  group('CareContact com consulta fixa', () {
    final contact = CareContact(
      id: 'terapeuta',
      role: CareContactRole.therapist,
      phone: '',
      updatedAt: DateTime(2026, 11, 1),
      nextAppointment: monday,
      appointmentRepeat: AppointmentRepeat.weekly,
      appointmentReminder: const AppointmentReminder(
        dayBefore: true,
        minutesBefore: 60,
        level: ReminderLevel.alarm,
      ),
    );

    test('a próxima consulta segue a repetição', () {
      expect(
        contact.upcomingAppointment(DateTime(2026, 12, 6)),
        DateTime(2026, 12, 7, 14),
      );
      expect(contact.hasUpcomingAppointment(DateTime(2027, 6, 1)), isTrue);
    });

    test('repetição e avisos voltam do JSON', () {
      final restored = CareContact.fromMap(contact.toMap());
      expect(restored.appointmentRepeat, AppointmentRepeat.weekly);
      expect(restored.reminder.dayBefore, isTrue);
      expect(restored.reminder.minutesBefore, 60);
      expect(restored.reminder.level, ReminderLevel.alarm);
    });

    test('JSON antigo lê consulta avulsa com o aviso padrão', () {
      final restored = CareContact.fromMap({
        'id': 'x',
        'role': 'psychiatrist',
        'phone': '',
        'updatedAt': '2026-11-01T00:00:00.000',
        'nextAppointment': '2026-12-10T07:30:00.000',
      });
      expect(restored.appointmentRepeat, AppointmentRepeat.none);
      expect(restored.appointmentReminder, isNull);
      expect(restored.reminder, AppointmentReminder.oneOff);
      expect(restored.toMap().containsKey('appointmentRepeat'), isFalse);
    });
  });
}
