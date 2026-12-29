import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/routine_mood/domain/mood_entry.dart';
import 'package:noa/features/state_of_mind/domain/state_of_mind_entry.dart';
import 'package:noa/features/therapist_export/domain/period_export_stats.dart';
import 'package:noa/integrations/health/models/daily_recovery_snapshot.dart';
import 'package:noa/integrations/health/models/sleep_record.dart';

SleepRecord _night(int day, {required int hours, int remMinutes = 90}) {
  final wake = DateTime(2026, 12, day, 7);
  return SleepRecord(
    date: DateTime(2026, 12, day),
    bedtime: wake.subtract(Duration(hours: hours)),
    wakeTime: wake,
    totalSleep: Duration(hours: hours),
    remSleep: Duration(minutes: remMinutes),
    deepSleep: const Duration(minutes: 60),
  );
}

MoodEntry _mood(
  String id,
  FocusState focus, {
  bool med = false,
  bool overload = false,
  Set<String> labels = const {},
  StateOfMindSource source = StateOfMindSource.lumen,
}) {
  return MoodEntry(
    id: id,
    timestamp: DateTime(2026, 12, 3, 10),
    valence: 3,
    energy: EnergyLevel.values.first,
    focus: focus,
    tookMedication: med,
    sensoryOverload: overload,
    emotionLabels: labels,
    emotionSource: source,
  );
}

void main() {
  test('sem dados: médias de sono zeradas e recuperação vazia', () {
    final stats = PeriodExportStats.from(sleepRecords: [], moodEntries: []);
    expect(stats.sleepNights, 0);
    expect(stats.avgSleepHours, 0);
    expect(stats.avgHrv, isNull);
    expect(stats.avgSteps, isNull);
    expect(stats.topEmotionLabels, isEmpty);
  });

  test('sono: média, REM e noites com déficit', () {
    final stats = PeriodExportStats.from(
      sleepRecords: [
        _night(1, hours: 5, remMinutes: 60),
        _night(2, hours: 7, remMinutes: 120),
        _night(3, hours: 9, remMinutes: 90),
      ],
      moodEntries: [],
    );
    expect(stats.sleepNights, 3);
    expect(stats.avgSleepHours, closeTo(7, 0.001));
    expect(stats.avgRemHours, closeTo(1.5, 0.001));
    expect(stats.deficitNights, 1);
  });

  test('check-ins contam foco, sobrecarga e remédio', () {
    final stats = PeriodExportStats.from(
      sleepRecords: [],
      moodEntries: [
        _mood('a', FocusState.paralyzed, overload: true),
        _mood('b', FocusState.paralyzed, med: true),
        _mood('c', FocusState.hyperfocus, med: true),
        _mood('d', FocusState.scattered),
        _mood('e', FocusState.focused),
      ],
    );
    expect(stats.paralyzedCount, 2);
    expect(stats.hyperfocusCount, 1);
    expect(stats.scatteredCount, 1);
    expect(stats.focusedCount, 1);
    expect(stats.sensoryCount, 1);
    expect(stats.medCount, 2);
  });

  test(
    'emoções mais frequentes primeiro; SoM do app Saúde contado à parte',
    () {
      final stats = PeriodExportStats.from(
        sleepRecords: [],
        moodEntries: [
          _mood('a', FocusState.focused, labels: {'calm', 'happy'}),
          _mood('b', FocusState.focused, labels: {'calm'}),
          _mood(
            'c',
            FocusState.focused,
            labels: {'anxious'},
            source: StateOfMindSource.appleHealth,
          ),
        ],
        appleHealthSomCount: 2,
      );
      expect(stats.topEmotionLabels.first.key, 'calm');
      expect(stats.topEmotionLabels.first.value, 2);
      expect(stats.somFromAppleCount, 3);
    },
  );

  test('recuperação ignora dia sem leitura em vez de contar como zero', () {
    final stats = PeriodExportStats.from(
      sleepRecords: [],
      moodEntries: [],
      recoverySnapshots: [
        DailyRecoverySnapshot(
          date: DateTime(2026, 12, 1),
          hrvMs: 30,
          steps: 2000,
        ),
        DailyRecoverySnapshot(date: DateTime(2026, 12, 2), hrvMs: 50),
        DailyRecoverySnapshot(date: DateTime(2026, 12, 3), steps: 6000),
      ],
    );
    expect(stats.avgHrv, closeTo(40, 0.001));
    expect(stats.avgSteps, closeTo(4000, 0.001));
    expect(stats.avgRestingHeartRate, isNull);
  });

  test('média de REM usa só as noites em que o aparelho mediu REM', () {
    final some = PeriodExportStats.from(
      sleepRecords: [
        _night(1, hours: 7, remMinutes: 90),
        _night(2, hours: 7, remMinutes: 0),
      ],
      moodEntries: [],
    );
    expect(some.avgRemHours, closeTo(1.5, 0.001));

    final none = PeriodExportStats.from(
      sleepRecords: [_night(1, hours: 7, remMinutes: 0)],
      moodEntries: [],
    );
    expect(none.avgRemHours, isNull);
    expect(_night(1, hours: 7, remMinutes: 0).hasRemDeficit, isFalse);
    expect(_night(1, hours: 7, remMinutes: 30).hasRemDeficit, isTrue);
  });
}
