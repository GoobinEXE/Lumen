import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/medications/service/reminder_schedule.dart';

void main() {
  group('doseSlotFor', () {
    // 28/12/2026 é segunda.
    final monday = DateTime(2026, 12, 28);
    const everyDay = [1, 2, 3, 4, 5, 6, 7];

    test('dose das 23:50 respondida à 00:10 é a de ontem', () {
      final at = DateTime(2026, 12, 29, 0, 10);
      final slot = DateTime(2026, 12, 28, 23, 50);
      expect(doseSlotFor(time: '23:50', at: at, weekday: 1), slot);
      expect(doseSlotFor(time: '23:50', at: at, daysOfWeek: everyDay), slot);
    });

    test('aviso no fuso antigo toca antes da hora local e é a de hoje', () {
      // São Paulo para Manaus: o das 08:00 toca às 07:00.
      final at = DateTime(2026, 12, 28, 7);
      final slot = DateTime(2026, 12, 28, 8);
      expect(doseSlotFor(time: '08:00', at: at, weekday: 1), slot);
      expect(doseSlotFor(time: '08:00', at: at, daysOfWeek: everyDay), slot);
      // Lisboa para São Paulo no inverno: três horas.
      expect(
        doseSlotFor(
          time: '08:00',
          at: monday.add(const Duration(hours: 5)),
          weekday: 1,
        ),
        slot,
      );
    });

    test('aviso da noite respondido na manhã seguinte é o da noite', () {
      final at = DateTime(2026, 12, 29, 9);
      final slot = DateTime(2026, 12, 28, 20);
      expect(doseSlotFor(time: '20:00', at: at, weekday: 1), slot);
      expect(doseSlotFor(time: '20:00', at: at, daysOfWeek: everyDay), slot);
    });

    test('aviso de sábado respondido na segunda é o de sábado', () {
      final at = DateTime(2026, 12, 28, 9);
      final slot = DateTime(2026, 12, 26, 8);
      expect(doseSlotFor(time: '08:00', at: at, weekday: 6), slot);
      // O alarme do iPhone não traz o dia: valem os dias do remédio.
      expect(doseSlotFor(time: '08:00', at: at, daysOfWeek: const [6]), slot);
    });

    test('aviso de ontem respondido depois da hora de hoje é o de ontem', () {
      expect(
        doseSlotFor(
          time: '08:00',
          at: DateTime(2026, 12, 29, 9),
          weekday: DateTime.monday,
        ),
        DateTime(2026, 12, 28, 8),
      );
    });
  });

  group('upcomingDoseOccurrences', () {
    test('inclui o horário de hoje quando ainda não passou', () {
      final fridayMorning = DateTime(2026, 9, 25, 7);
      expect(fridayMorning.weekday, DateTime.friday);

      final slots = upcomingDoseOccurrences(
        now: fridayMorning,
        scheduledTimes: const ['08:00'],
        daysOfWeek: const [DateTime.friday],
      );

      expect(slots, hasLength(1));
      expect(slots.single.at, DateTime(2026, 9, 25, 8));
      expect(slots.single.weekday, DateTime.friday);
    });

    test('passa para a próxima semana se o horário de hoje já passou', () {
      final fridayLate = DateTime(2026, 9, 25, 9);
      final slots = upcomingDoseOccurrences(
        now: fridayLate,
        scheduledTimes: const ['08:00'],
        daysOfWeek: const [DateTime.friday],
      );

      expect(slots.single.at, DateTime(2026, 10, 2, 8));
    });

    test('ignora o dia de hoje quando ele não está na lista', () {
      final sunday = DateTime(2026, 9, 27, 10);
      expect(sunday.weekday, DateTime.sunday);

      final slots = upcomingDoseOccurrences(
        now: sunday,
        scheduledTimes: const ['08:00'],
        daysOfWeek: const [1, 2, 3, 4, 5],
      );

      expect(slots, hasLength(5));
      expect(slots.every((slot) => slot.at.weekday != DateTime.sunday), isTrue);
      expect(slots.first.at, DateTime(2026, 9, 28, 8));
      expect(slots.first.weekday, DateTime.monday);
    });

    test(
      'remédio com 2 horários no mesmo dia gera 2 ocorrências por dia da semana',
      () {
        final fridayMorning = DateTime(2026, 9, 25, 7);
        expect(fridayMorning.weekday, DateTime.friday);

        final slots = upcomingDoseOccurrences(
          now: fridayMorning,
          scheduledTimes: const ['08:00', '14:00'],
          daysOfWeek: const [DateTime.friday],
        );

        expect(slots, hasLength(2));
        expect(slots.map((slot) => slot.time).toList(), ['08:00', '14:00']);
        expect(slots.every((slot) => slot.weekday == DateTime.friday), isTrue);
        expect(slots[0].at, DateTime(2026, 9, 25, 8));
        expect(slots[1].at, DateTime(2026, 9, 25, 14));
      },
    );

    test(
      '3 horários em 2 dias da semana geram 6 ocorrências, sem duplicar',
      () {
        final mondayMorning = DateTime(2026, 9, 21, 6);
        expect(mondayMorning.weekday, DateTime.monday);

        final slots = upcomingDoseOccurrences(
          now: mondayMorning,
          scheduledTimes: const ['08:00', '14:00', '20:00'],
          daysOfWeek: const [DateTime.monday, DateTime.thursday],
        );

        expect(slots, hasLength(6));
        final uniqueMoments = slots.map((slot) => slot.at).toSet();
        expect(uniqueMoments, hasLength(6));
      },
    );
  });

  group('doseNotificationId', () {
    test('é estável para o mesmo medicamento, horário e dia da semana', () {
      final first = doseNotificationId(
        medicationId: 'med-1',
        time: '08:00',
        weekday: DateTime.monday,
      );
      final second = doseNotificationId(
        medicationId: 'med-1',
        time: '08:00',
        weekday: DateTime.monday,
      );

      expect(first, second);
    });

    test(
      'é distinto para horários diferentes do mesmo medicamento, mesmo dia',
      () {
        final morning = doseNotificationId(
          medicationId: 'med-1',
          time: '08:00',
          weekday: DateTime.monday,
        );
        final afternoon = doseNotificationId(
          medicationId: 'med-1',
          time: '14:00',
          weekday: DateTime.monday,
        );

        expect(morning, isNot(afternoon));
      },
    );

    test('é distinto para o mesmo horário em dias da semana diferentes', () {
      final monday = doseNotificationId(
        medicationId: 'med-1',
        time: '08:00',
        weekday: DateTime.monday,
      );
      final tuesday = doseNotificationId(
        medicationId: 'med-1',
        time: '08:00',
        weekday: DateTime.tuesday,
      );

      expect(monday, isNot(tuesday));
    });

    test(
      'três horários do mesmo remédio em dois dias geram 6 ids distintos',
      () {
        final times = ['08:00', '14:00', '20:00'];
        final weekdays = [DateTime.monday, DateTime.thursday];
        final ids = <int>{
          for (final time in times)
            for (final weekday in weekdays)
              doseNotificationId(
                medicationId: 'med-1',
                time: time,
                weekday: weekday,
              ),
        };

        expect(ids, hasLength(6));
      },
    );

    test('é distinto entre medicamentos diferentes, mesmo horário e dia', () {
      final medA = doseNotificationId(
        medicationId: 'med-a',
        time: '08:00',
        weekday: DateTime.monday,
      );
      final medB = doseNotificationId(
        medicationId: 'med-b',
        time: '08:00',
        weekday: DateTime.monday,
      );

      expect(medA, isNot(medB));
    });
  });

  group('reminderLaunchIntent', () {
    final payload = ReminderPayload(
      kind: medicationDoseKind,
      medicationId: 'med-1',
      name: 'Lisdexanfetamina',
      time: '08:00',
    ).encode();

    test('toque no corpo abre remédios', () {
      expect(
        reminderLaunchIntent(
          dismissed: false,
          selectedAction: false,
          payload: payload,
        ),
        ReminderLaunchIntent.openMedications,
      );
    });

    test('Tomar grava a dose', () {
      expect(
        reminderLaunchIntent(
          dismissed: false,
          selectedAction: true,
          actionId: medicationActionTaken,
          payload: payload,
        ),
        ReminderLaunchIntent.taken,
      );
    });

    test('Adiar empurra a dose', () {
      expect(
        reminderLaunchIntent(
          dismissed: false,
          selectedAction: true,
          actionId: medicationActionSnooze,
          payload: payload,
        ),
        ReminderLaunchIntent.snooze,
      );
    });

    test('dispensar não abre nem grava', () {
      expect(
        reminderLaunchIntent(
          dismissed: true,
          selectedAction: false,
          payload: payload,
        ),
        ReminderLaunchIntent.ignore,
      );
    });

    test('dispensar com Tomar também não grava a dose', () {
      expect(
        reminderLaunchIntent(
          dismissed: true,
          selectedAction: true,
          actionId: medicationActionTaken,
          payload: payload,
        ),
        ReminderLaunchIntent.ignore,
      );
    });

    test('payload quebrado ou incompleto não vira dose tomada', () {
      expect(
        reminderLaunchIntent(
          dismissed: false,
          selectedAction: true,
          actionId: medicationActionTaken,
          payload: '{',
        ),
        ReminderLaunchIntent.ignore,
      );
      expect(
        reminderLaunchIntent(
          dismissed: false,
          selectedAction: true,
          actionId: medicationActionTaken,
          payload: '{"kind":"dose","name":"Lisdexanfetamina"}',
        ),
        ReminderLaunchIntent.ignore,
      );
      expect(
        reminderLaunchIntent(
          dismissed: false,
          selectedAction: true,
          actionId: 'apagar',
          payload: payload,
        ),
        ReminderLaunchIntent.ignore,
      );
    });

    test('minutos que não são inteiros saem do payload', () {
      final decoded = ReminderPayload.decode(
        '{"kind":"snooze","medicationId":"med-1","name":"Lisdexanfetamina","time":"08:00","minutes":"15"}',
      );

      expect(decoded, isNotNull);
      expect(decoded!.minutes, isNull);
      expect(decoded.medicationId, 'med-1');
    });
  });

  group('horário inválido', () {
    test('texto ilegível e hora fora do relógio não geram alarme', () {
      final fridayMorning = DateTime(2026, 9, 25, 7);
      final slots = upcomingDoseOccurrences(
        now: fridayMorning,
        scheduledTimes: const ['08:00', 'manha', '25:00'],
        daysOfWeek: const [DateTime.friday],
      );

      expect(slots, hasLength(1));
      expect(slots.single.at, DateTime(2026, 9, 25, 8));
    });

    test('dia ou minuto impossível não tem próxima ocorrência', () {
      final now = DateTime(2026, 9, 25, 7);
      expect(
        nextDoseOccurrence(now: now, weekday: 0, hour: 8, minute: 0),
        isNull,
      );
      expect(
        nextDoseOccurrence(now: now, weekday: 8, hour: 8, minute: 0),
        isNull,
      );
      expect(
        nextDoseOccurrence(now: now, weekday: DateTime.friday, hour: 24, minute: 0),
        isNull,
      );
      expect(
        nextDoseOccurrence(now: now, weekday: DateTime.friday, hour: 8, minute: 60),
        isNull,
      );
    });

    test('o id da notificação não muda para a mesma dose', () {
      final friday = doseNotificationId(
        medicationId: 'med-1',
        time: '08:00',
        weekday: DateTime.friday,
      );
      expect(
        doseNotificationId(
          medicationId: 'med-1',
          time: '08:00',
          weekday: DateTime.friday,
        ),
        friday,
      );
      expect(
        doseNotificationId(
          medicationId: 'med-1',
          time: '08:00',
          weekday: DateTime.saturday,
        ),
        isNot(friday),
      );
      expect(friday, greaterThan(0));
      expect(
        snoozeNotificationId('log-1'),
        snoozeNotificationId('log-1'),
      );
    });
  });
}
