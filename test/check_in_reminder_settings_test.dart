import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/notifications/reminder_level.dart';
import 'package:noa/features/check_in_reminders/domain/check_in_reminder_settings.dart';

void main() {
  final day = DateTime(2026, 12, 7);
  const on = CheckInReminderSettings(enabled: true);

  test('desligado não planeja nada', () {
    expect(
      checkInReminderTimes(settings: const CheckInReminderSettings(), day: day),
      isEmpty,
    );
  });

  test('almoço e jantar fixos mais dois sorteados, 1 h entre eles', () {
    final times = checkInReminderTimes(settings: on, day: day);
    expect(times, hasLength(4));
    expect(times, contains(DateTime(2026, 12, 7, 12, 30)));
    expect(times, contains(DateTime(2026, 12, 7, 19, 30)));
    for (var i = 1; i < times.length; i++) {
      expect(times[i].difference(times[i - 1]) >= checkInReminderGap, isTrue);
    }
  });

  test('sorteados ficam dentro da janela do ritmo do Perfil', () {
    final settings = on.copyWith(fixedTimes: const [], randomPerDay: 3);
    for (var d = 1; d <= 20; d++) {
      final times = checkInReminderTimes(
        settings: settings,
        day: DateTime(2026, 12, d),
        wakeTime: '07:00',
        sleepTime: '23:00',
      );
      for (final at in times) {
        final minutes = at.hour * 60 + at.minute;
        expect(minutes, greaterThanOrEqualTo(7 * 60 + 30));
        expect(minutes, lessThanOrEqualTo(22 * 60));
      }
    }
  });

  test('o mesmo dia sorteia os mesmos horários', () {
    final a = checkInReminderTimes(settings: on, day: day);
    final b = checkInReminderTimes(settings: on, day: day);
    expect(a, b);
  });

  test('dormir de madrugada fecha a janela às 23:00', () {
    final settings = on.copyWith(fixedTimes: const [], randomPerDay: 3);
    final times = checkInReminderTimes(
      settings: settings,
      day: day,
      wakeTime: '10:00',
      sleepTime: '02:00',
    );
    for (final at in times) {
      expect(at.hour * 60 + at.minute, lessThanOrEqualTo(23 * 60));
      expect(at.hour * 60 + at.minute, greaterThanOrEqualTo(10 * 60 + 30));
    }
  });

  test('JSON volta igual e limita o sorteio', () {
    const settings = CheckInReminderSettings(
      enabled: true,
      fixedTimes: ['08:00', '13:00'],
      randomPerDay: 1,
      level: ReminderLevel.highlighted,
    );
    final restored = CheckInReminderSettings.fromMap(settings.toMap());
    expect(restored.enabled, isTrue);
    expect(restored.fixedTimes, ['08:00', '13:00']);
    expect(restored.randomPerDay, 1);
    expect(restored.level, ReminderLevel.highlighted);
    expect(
      CheckInReminderSettings.fromMap({'randomPerDay': 9}).randomPerDay,
      CheckInReminderSettings.maxRandomPerDay,
    );
  });
}
