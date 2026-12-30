import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/time/lumen_day.dart';
import 'package:noa/core/time/lumen_day_store.dart';
import 'package:noa/integrations/health/models/sleep_record.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('LumenDayClock sem sono lido', () {
    const clock = LumenDayClock();

    test('madrugada antes do corte é do dia anterior', () {
      expect(
        clock.dayOf(DateTime(2026, 12, 11, 1, 30)),
        DateTime(2026, 12, 10),
      );
      expect(
        clock.dayOf(DateTime(2026, 12, 11, 4, 59)),
        DateTime(2026, 12, 10),
      );
    });

    test('depois do corte já é o novo dia', () {
      expect(clock.dayOf(DateTime(2026, 12, 11, 5)), DateTime(2026, 12, 11));
      expect(
        clock.dayOf(DateTime(2026, 12, 11, 23, 50)),
        DateTime(2026, 12, 11),
      );
    });

    test('virada de mês e de ano', () {
      expect(clock.dayOf(DateTime(2027, 1, 1, 2)), DateTime(2026, 12, 31));
      expect(clock.dayOf(DateTime(2026, 3, 1, 0, 10)), DateTime(2026, 2, 28));
    });
  });

  group('corte pela hora de acordar', () {
    test('2 h antes de acordar, entre 04:00 e 07:00', () {
      expect(LumenDayClock.cutoffForWakeTime('07:00'), 5 * 60);
      expect(LumenDayClock.cutoffForWakeTime('08:30'), 6 * 60 + 30);
      expect(LumenDayClock.cutoffForWakeTime('05:00'), 4 * 60);
      expect(LumenDayClock.cutoffForWakeTime('11:00'), 7 * 60);
    });

    test('sem hora de acordar, 05:00', () {
      expect(LumenDayClock.cutoffForWakeTime(null), 5 * 60);
      expect(LumenDayClock.cutoffForWakeTime('7h'), 5 * 60);
    });
  });

  group('LumenDayClock com o sono lido', () {
    test('antes do despertar desta madrugada ainda é o dia anterior', () {
      final clock = LumenDayClock(
        lastSleep: SleepBoundary(
          onset: DateTime(2026, 12, 11, 3, 10),
          wake: DateTime(2026, 12, 11, 10, 40),
        ),
      );
      // Às 02:50 a pessoa ainda não tinha dormido: segue no dia anterior.
      expect(
        clock.dayOf(DateTime(2026, 12, 11, 2, 50)),
        DateTime(2026, 12, 10),
      );
      expect(
        clock.dayOf(DateTime(2026, 12, 11, 10, 41)),
        DateTime(2026, 12, 11),
      );
    });

    test('quem acordou cedo começa o dia antes do corte', () {
      final clock = LumenDayClock(
        lastSleep: SleepBoundary(
          onset: DateTime(2026, 12, 10, 22),
          wake: DateTime(2026, 12, 11, 4, 20),
        ),
      );
      expect(
        clock.dayOf(DateTime(2026, 12, 11, 4, 30)),
        DateTime(2026, 12, 11),
      );
    });

    test('cochilo não separa dois dias', () {
      final clock = LumenDayClock(
        lastSleep: SleepBoundary(
          onset: DateTime(2026, 12, 11, 1),
          wake: DateTime(2026, 12, 11, 2),
        ),
      );
      expect(clock.dayOf(DateTime(2026, 12, 11, 3)), DateTime(2026, 12, 10));
    });

    test('sono de outra data cai no corte do relógio', () {
      final clock = LumenDayClock(
        lastSleep: SleepBoundary(
          onset: DateTime(2026, 12, 9, 23),
          wake: DateTime(2026, 12, 10, 7),
        ),
      );
      expect(clock.dayOf(DateTime(2026, 12, 11, 1)), DateTime(2026, 12, 10));
      expect(clock.dayOf(DateTime(2026, 12, 11, 8)), DateTime(2026, 12, 11));
    });
  });

  test('janela de relógio vai do corte ao corte do dia seguinte', () {
    const clock = LumenDayClock(cutoffMinutes: 5 * 60);
    expect(
      clock.windowStart(DateTime(2026, 12, 10)),
      DateTime(2026, 12, 10, 5),
    );
    expect(clock.windowEnd(DateTime(2026, 12, 10)), DateTime(2026, 12, 11, 5));
    expect(clock.isNightClock(30), isTrue);
    expect(clock.isNightClock(5 * 60), isFalse);
  });

  group('último sono guardado', () {
    SleepRecord night(DateTime bed, DateTime wake) => SleepRecord(
      date: DateTime(wake.year, wake.month, wake.day),
      bedtime: bed,
      wakeTime: wake,
      totalSleep: wake.difference(bed),
    );

    test('guarda a noite mais recente e ignora noite mais velha', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final changed = await rememberLastSleep(prefs, [
        night(DateTime(2026, 12, 9, 23), DateTime(2026, 12, 10, 7)),
        night(DateTime(2026, 12, 11, 0, 40), DateTime(2026, 12, 11, 8)),
      ]);
      expect(changed, isTrue);
      expect(readLastSleep(prefs)?.onset, DateTime(2026, 12, 11, 0, 40));

      final again = await rememberLastSleep(prefs, [
        night(DateTime(2026, 12, 9, 23), DateTime(2026, 12, 10, 7)),
      ]);
      expect(again, isFalse);
      expect(readLastSleep(prefs)?.wake, DateTime(2026, 12, 11, 8));
    });

    test('relógio usa a hora de acordar do Perfil', () async {
      SharedPreferences.setMockInitialValues({
        'noa_user_profile_v1':
            '{"id":"x","rhythm":{"wakeTime":"08:30"},'
            '"updatedAt":"2026-12-01T00:00:00.000"}',
      });
      final prefs = await SharedPreferences.getInstance();
      expect(readLumenDayClock(prefs).cutoffMinutes, 6 * 60 + 30);
      expect(
        lumenToday(prefs, now: DateTime(2026, 12, 11, 6)),
        DateTime(2026, 12, 10),
      );
    });
  });
}
