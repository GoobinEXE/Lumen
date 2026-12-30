import 'package:flutter_test/flutter_test.dart';
import 'package:noa/integrations/samsung_health_bridge/samsung_sleep_mapper.dart';

int ms(DateTime t) => t.millisecondsSinceEpoch;

Map<String, dynamic> stage(DateTime s, DateTime e, String type) => {
  'startMs': ms(s),
  'endMs': ms(e),
  'stage': type,
};

void main() {
  test('noite que cruza a meia-noite conta no dia de acordar e soma os '
      'estágios', () {
    final bed = DateTime(2026, 11, 10, 23, 30);
    final wake = DateTime(2026, 11, 11, 7, 0);
    final nights = SamsungSleepMapper.nights([
      {
        'startMs': ms(bed),
        'endMs': ms(wake),
        'durationMinutes': 999,
        'stages': [
          stage(bed, DateTime(2026, 11, 11, 1, 0), 'LIGHT'),
          stage(
            DateTime(2026, 11, 11, 1, 0),
            DateTime(2026, 11, 11, 2, 30),
            'DEEP',
          ),
          stage(
            DateTime(2026, 11, 11, 2, 30),
            DateTime(2026, 11, 11, 2, 45),
            'AWAKE',
          ),
          stage(
            DateTime(2026, 11, 11, 2, 45),
            DateTime(2026, 11, 11, 4, 15),
            'REM',
          ),
          stage(DateTime(2026, 11, 11, 4, 15), wake, 'LIGHT'),
        ],
      },
    ]);

    expect(nights, hasLength(1));
    final night = nights.single;
    expect(night.date, DateTime(2026, 11, 11));
    expect(night.bedtime, bed);
    expect(night.wakeTime, wake);
    expect(night.deepSleep, const Duration(minutes: 90));
    expect(night.remSleep, const Duration(minutes: 90));
    expect(night.lightSleep, const Duration(minutes: 255));
    expect(night.awakeDuration, const Duration(minutes: 15));
    // Com estágios, o total é leve + profundo + REM; a duração do SDK não manda.
    expect(night.totalSleep, const Duration(minutes: 435));
  });

  test('cochilo no mesmo dia não substitui a noite', () {
    final nights = SamsungSleepMapper.nights([
      {
        'startMs': ms(DateTime(2026, 11, 11, 14, 0)),
        'endMs': ms(DateTime(2026, 11, 11, 14, 40)),
        'durationMinutes': 40,
        'stages': const [],
      },
      {
        'startMs': ms(DateTime(2026, 11, 10, 23, 0)),
        'endMs': ms(DateTime(2026, 11, 11, 6, 0)),
        'durationMinutes': 400,
        'stages': const [],
      },
    ]);

    expect(nights, hasLength(1));
    expect(nights.single.totalSleep, const Duration(minutes: 400));
    expect(nights.single.bedtime, DateTime(2026, 11, 10, 23));
  });

  test('sem estágios nem duração usa fim menos início', () {
    final nights = SamsungSleepMapper.nights([
      {
        'startMs': ms(DateTime(2026, 11, 9, 0, 0)),
        'endMs': ms(DateTime(2026, 11, 9, 6, 30)),
        'durationMinutes': null,
        'stages': const [],
      },
    ]);

    expect(nights.single.totalSleep, const Duration(minutes: 390));
    expect(nights.single.remSleep, Duration.zero);
  });

  test('sessão inválida ou sem sono fica de fora', () {
    final t = DateTime(2026, 11, 8, 6);
    final nights = SamsungSleepMapper.nights([
      {'startMs': ms(t), 'endMs': ms(t), 'stages': const []},
      {'startMs': null, 'endMs': ms(t), 'stages': const []},
      {
        'startMs': ms(t),
        'endMs': ms(t.add(const Duration(hours: 1))),
        'stages': [stage(t, t.add(const Duration(hours: 1)), 'AWAKE')],
      },
    ]);

    expect(nights, isEmpty);
  });

  test('várias noites saem da mais recente para a mais antiga', () {
    Map<String, dynamic> night(int day) => {
      'startMs': ms(DateTime(2026, 11, day - 1, 23)),
      'endMs': ms(DateTime(2026, 11, day, 7)),
      'durationMinutes': 420,
      'stages': const [],
    };
    final nights = SamsungSleepMapper.nights([night(5), night(7), night(6)]);

    expect(nights.map((n) => n.date.day), [7, 6, 5]);
  });
}
