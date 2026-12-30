import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/routine_mood/domain/mood_entry.dart';
import 'package:noa/features/sleep_analytics/domain/pattern_engine.dart';
import 'package:noa/features/sleep_analytics/domain/pattern_finding.dart';
import 'package:noa/integrations/health/models/daily_recovery_snapshot.dart';
import 'package:noa/integrations/health/models/sleep_record.dart';

/// Sexta. Os 30 dias anteriores passam pela troca de horário de Nova York
/// (01/11/2026), útil ao rodar com `TZ=America/New_York`.
final today = DateTime(2026, 11, 20);

DateTime dayBack(int back) =>
    DateTime(today.year, today.month, today.day - back);

/// Check-in que sozinho não é dia difícil nem bom, a não ser pelos campos.
MoodEntry checkIn(
  int back, {
  int hour = 10,
  DateTime? at,
  int valence = 3,
  FocusState focus = FocusState.scattered,
  EnergyLevel energy = EnergyLevel.balanced,
  bool overload = false,
  Set<IntakeTag> intake = const {},
  bool closing = false,
}) {
  final day = dayBack(back);
  final timestamp = at ?? DateTime(day.year, day.month, day.day, hour);
  return MoodEntry(
    id: '$back-${timestamp.toIso8601String()}',
    timestamp: timestamp,
    valence: valence,
    energy: energy,
    focus: focus,
    sensoryOverload: overload,
    intakeTags: intake,
    assignedDay: day,
    isDayClosing: closing,
  );
}

/// Check-in travado quando [hard]; senão, neutro.
MoodEntry mood(int back, {required bool hard}) =>
    checkIn(back, focus: hard ? FocusState.paralyzed : FocusState.scattered);

/// Noite que termina na manhã do dia [back]. 6h30 com 90 min de REM não
/// dispara nenhuma regra de sono.
SleepRecord night(
  int back, {
  double hours = 6.5,
  int rem = 90,
  int deep = 60,
  DateTime? bedtime,
}) {
  final wake = dayBack(back).add(const Duration(hours: 7));
  final total = Duration(minutes: (hours * 60).round());
  return SleepRecord(
    date: dayBack(back),
    bedtime: bedtime ?? wake.subtract(total),
    wakeTime: wake,
    totalSleep: total,
    remSleep: Duration(minutes: rem),
    deepSleep: Duration(minutes: deep),
  );
}

typedef Row = ({int back, bool factor, bool hit});

/// Um dia por linha, a partir de ontem: [withHits] de [withDays] dias com o
/// fator e [withoutHits] de [withoutDays] sem ele.
List<Row> table(int withHits, int withDays, int withoutHits, int withoutDays) =>
    [
      for (var i = 0; i < withDays; i++)
        (back: i + 1, factor: true, hit: i < withHits),
      for (var i = 0; i < withoutDays; i++)
        (back: withDays + i + 1, factor: false, hit: i < withoutHits),
    ];

PatternReport analyze({
  List<MoodEntry> moods = const [],
  List<SleepRecord> nights = const [],
  List<DailyRecoverySnapshot> recovery = const [],
  int periodDays = 30,
  String? sleepTime,
  List<int> workDays = const [],
}) => PatternEngine.analyze(
  moodEntries: moods,
  sleepRecords: nights,
  recoverySnapshots: recovery,
  today: today,
  periodDays: periodDays,
  sleepTime: sleepTime,
  workDays: workDays,
);

/// Tabela posta na regra de noite curta × dia difícil, num período de 90
/// dias. Começa em hoje para caberem os 90.
PatternFinding shortSleep(List<Row> rows) => find(
  analyze(
    moods: [for (final r in rows) mood(r.back - 1, hard: r.hit)],
    nights: [
      for (final r in rows) night(r.back - 1, hours: r.factor ? 5 : 6.5),
    ],
    periodDays: 90,
  ),
  PatternRule.shortSleepHardDay,
)!;

PatternFinding? find(PatternReport report, PatternRule rule) {
  for (final f in report.findings) {
    if (f.rule == rule) return f;
  }
  return null;
}

void expectCounts(PatternFinding? f, int a, int n, int b, int m) {
  expect(f, isNotNull);
  expect(
    [f!.withFactor.hits, f.withFactor.days],
    [a, n],
    reason: 'com o fator',
  );
  expect(
    [f.withoutFactor.hits, f.withoutFactor.days],
    [b, m],
    reason: 'sem o fator',
  );
}

void main() {
  group('cada regra encontra o próprio padrão', () {
    // 6 de 6 contra 0 de 6: p = 1/924.
    final rows = table(6, 6, 0, 6);
    final hardMoods = [for (final r in rows) mood(r.back, hard: r.hit)];
    final goodMoods = [
      for (final r in rows)
        checkIn(
          r.back,
          focus: r.hit ? FocusState.focused : FocusState.scattered,
        ),
    ];
    final overloadMoods = [
      for (final r in rows) checkIn(r.back, overload: r.hit),
    ];

    void expectPattern(
      PatternReport report,
      PatternRule rule,
      PatternOutcome outcome,
    ) {
      final f = find(report, rule);
      expectCounts(f, 6, 6, 0, 6);
      expect(f!.outcome, outcome);
      expect(f.status, PatternStatus.consistent);
      expect(f.pValue, closeTo(1 / 924, 1e-12));
    }

    test('pouco REM e dia difícil', () {
      expectPattern(
        analyze(
          moods: hardMoods,
          nights: [
            for (final r in rows) night(r.back, rem: r.factor ? 74 : 75),
          ],
        ),
        PatternRule.remHardDay,
        PatternOutcome.hardDay,
      );
    });

    test('noite curta e dia difícil, com energia esgotada', () {
      expectPattern(
        analyze(
          moods: [
            for (final r in rows)
              checkIn(
                r.back,
                energy: r.hit ? EnergyLevel.drained : EnergyLevel.low,
              ),
          ],
          nights: [
            for (final r in rows) night(r.back, hours: r.factor ? 5.9 : 6),
          ],
        ),
        PatternRule.shortSleepHardDay,
        PatternOutcome.hardDay,
      );
    });

    test('dormir mais de 30 min depois do planejado', () {
      DateTime onset(Row r) {
        final eve = dayBack(r.back + 1);
        if (!r.factor) return DateTime(eve.year, eve.month, eve.day, 23, 30);
        // Metade dos atrasos antes da meia-noite, metade depois.
        return r.back.isEven
            ? DateTime(eve.year, eve.month, eve.day, 23, 31)
            : DateTime(eve.year, eve.month, eve.day + 1, 0, 40);
      }

      expectPattern(
        analyze(
          moods: hardMoods,
          nights: [for (final r in rows) night(r.back, bedtime: onset(r))],
          sleepTime: '23:00',
        ),
        PatternRule.lateBedtimeHardDay,
        PatternOutcome.hardDay,
      );
    });

    test('HRV baixa e dia difícil', () {
      expectPattern(
        analyze(
          moods: hardMoods,
          recovery: [
            for (final r in rows)
              DailyRecoverySnapshot(
                date: dayBack(r.back),
                hrvMs: r.factor ? 39 : 40,
              ),
          ],
        ),
        PatternRule.hrvHardDay,
        PatternOutcome.hardDay,
      );
    });

    test('poucos passos e dia difícil', () {
      expectPattern(
        analyze(
          moods: hardMoods,
          recovery: [
            for (final r in rows)
              DailyRecoverySnapshot(
                date: dayBack(r.back),
                steps: r.factor ? 3999 : 4000,
              ),
          ],
        ),
        PatternRule.movementHardDay,
        PatternOutcome.hardDay,
      );
    });

    test('pouca luz do dia e humor baixo', () {
      expectPattern(
        analyze(
          moods: [
            for (final r in rows) checkIn(r.back, valence: r.hit ? 2 : 3),
          ],
          recovery: [
            for (final r in rows)
              DailyRecoverySnapshot(
                date: dayBack(r.back),
                timeInDaylightMinutes: r.factor ? 19 : 20,
              ),
          ],
        ),
        PatternRule.daylightLowMood,
        PatternOutcome.lowMood,
      );
    });

    test('som alto no ambiente ou no fone e sobrecarga', () {
      expectPattern(
        analyze(
          moods: overloadMoods,
          recovery: [
            for (final r in rows)
              r.back.isEven
                  ? DailyRecoverySnapshot(
                      date: dayBack(r.back),
                      avgEnvironmentalDb: r.factor ? 70 : 69,
                    )
                  : DailyRecoverySnapshot(
                      date: dayBack(r.back),
                      avgHeadphoneDb: r.factor ? 80 : 79,
                    ),
          ],
        ),
        PatternRule.noiseOverload,
        PatternOutcome.overload,
      );
    });

    test('dia de trabalho e sobrecarga', () {
      // De 19/11 (quinta) para trás, 14 dias: 10 úteis e 4 de fim de semana.
      final f = find(
        analyze(
          moods: [
            for (var back = 1; back <= 14; back++)
              checkIn(back, overload: dayBack(back).weekday <= 5),
          ],
          workDays: const [1, 2, 3, 4, 5],
        ),
        PatternRule.workdayOverload,
      );
      expectCounts(f, 10, 10, 0, 4);
      expect(f!.outcome, PatternOutcome.overload);
      expect(f.status, PatternStatus.consistent);
      expect(f.pValue, closeTo(1 / 1001, 1e-12));
    });

    test('noite de 7 horas e dia bom', () {
      expectPattern(
        analyze(
          moods: goodMoods,
          nights: [
            for (final r in rows) night(r.back, hours: r.factor ? 7 : 6.9),
          ],
        ),
        PatternRule.goodSleepGoodDay,
        PatternOutcome.goodDay,
      );
    });

    test('exercício e dia bom; passos sem exercício valem 0 min', () {
      expectPattern(
        analyze(
          moods: goodMoods,
          recovery: [
            for (final r in rows)
              DailyRecoverySnapshot(
                date: dayBack(r.back),
                steps: 6000,
                exerciseMinutes: r.factor ? 20 : null,
              ),
          ],
        ),
        PatternRule.exerciseGoodDay,
        PatternOutcome.goodDay,
      );
    });

    // Nas duas regras de substância, `r.back - 1` é a noite que vem depois
    // do dia `r.back`.
    test('álcool e pouco REM na noite seguinte', () {
      expectPattern(
        analyze(
          moods: [
            for (final r in rows)
              checkIn(r.back, intake: r.factor ? {IntakeTag.alcohol} : {}),
          ],
          nights: [
            for (final r in rows) night(r.back - 1, rem: r.hit ? 40 : 90),
          ],
        ),
        PatternRule.alcoholRem,
        PatternOutcome.lowRem,
      );
    });

    test('cafeína depois das 14h e noite seguinte curta', () {
      expectPattern(
        analyze(
          moods: [
            for (final r in rows)
              checkIn(
                r.back,
                hour: r.factor ? 14 : 13,
                intake: const {IntakeTag.caffeine},
              ),
          ],
          nights: [
            for (final r in rows) night(r.back - 1, hours: r.hit ? 5 : 6.5),
          ],
        ),
        PatternRule.caffeineShortNight,
        PatternOutcome.shortNight,
      );
    });
  });

  group('o que não é padrão', () {
    test('quem anda pouco todo dia não ganha padrão de passos', () {
      final report = analyze(
        moods: [
          for (var back = 1; back <= 20; back++) mood(back, hard: back <= 12),
        ],
        recovery: [
          for (var back = 1; back <= 20; back++)
            DailyRecoverySnapshot(date: dayBack(back), steps: 1500),
        ],
      );

      final f = find(report, PatternRule.movementHardDay);
      expectCounts(f, 12, 20, 0, 0);
      expect(f!.status, PatternStatus.tooFewDays);
      expect(report.patterns, isEmpty);
    });

    test('mesma proporção dos dois lados não é diferença', () {
      final f = shortSleep(table(6, 10, 6, 10));
      expect(f.status, PatternStatus.noDifference);
      expect(f.isPattern, isFalse);
    });

    test('diferença contra a direção da regra não é padrão', () {
      final f = shortSleep(table(0, 6, 6, 6));
      expect(f.status, PatternStatus.noDifference);
      expect(f.pValue, closeTo(1, 1e-12));
    });

    test('dia com foco e trava é difícil, e hiperfoco sozinho não é bom', () {
      final report = analyze(
        moods: [
          checkIn(1, focus: FocusState.focused),
          checkIn(1, hour: 16, focus: FocusState.paralyzed),
          checkIn(2, focus: FocusState.hyperfocus),
          checkIn(3, valence: 4),
        ],
        nights: [for (var back = 1; back <= 3; back++) night(back, hours: 8)],
      );
      expectCounts(find(report, PatternRule.goodSleepGoodDay), 1, 3, 0, 0);
      expectCounts(find(report, PatternRule.shortSleepHardDay), 0, 0, 1, 3);
    });
  });

  group('mínimo de dias', () {
    test('9 dias não bastam e 10 bastam', () {
      expect(shortSleep(table(4, 4, 0, 5)).status, PatternStatus.tooFewDays);
      expect(shortSleep(table(5, 5, 0, 5)).status, PatternStatus.consistent);
    });

    test('2 dias de um lado não bastam e 3 bastam', () {
      final two = shortSleep(table(2, 2, 0, 20));
      expect(two.status, PatternStatus.tooFewDays);
      expect(two.pValue, 1);
      expect(shortSleep(table(18, 18, 0, 2)).status, PatternStatus.tooFewDays);
      expect(shortSleep(table(3, 3, 0, 20)).status, PatternStatus.consistent);
    });

    test('7 dias nunca dão padrão, mesmo com dados perfeitos', () {
      final report = analyze(
        moods: [
          for (var back = 0; back < 30; back++) mood(back, hard: back.isEven),
        ],
        nights: [
          for (var back = 0; back < 30; back++)
            night(back, hours: back.isEven ? 5 : 8, rem: back.isEven ? 30 : 90),
        ],
        periodDays: 7,
      );
      expect(report.checkInDays, 7);
      expect(report.patterns, isEmpty);
      expect(
        report.findings.map((f) => f.status),
        everyElement(PatternStatus.tooFewDays),
      );
    });
  });

  group('teste de Fisher', () {
    // Frações exatas de um script à parte: soma de C(K,x)·C(N-K,n-x) sobre
    // C(N,n), com fractions.Fraction e math.comb do Python.
    void expectFisher(
      List<int> t,
      double expected,
      PatternStatus status, {
      double tolerance = 1e-12,
    }) {
      final f = shortSleep(table(t[0], t[1], t[2], t[3]));
      expectCounts(f, t[0], t[1], t[2], t[3]);
      expect(f.pValue, closeTo(expected, tolerance), reason: '$t');
      expect(f.status, status, reason: '$t');
    }

    test('bate com a conta exata em tabelas pequenas', () {
      expectFisher([5, 5, 0, 5], 1 / 252, PatternStatus.consistent);
      expectFisher([3, 3, 2, 7], 1 / 12, PatternStatus.emerging);
      expectFisher([1, 5, 4, 5], 251 / 252, PatternStatus.noDifference);
      expectFisher([3, 5, 3, 5], 31 / 42, PatternStatus.noDifference);
    });

    test('diferença de 60 pontos em 10 dias é só um sinal inicial', () {
      expectFisher([4, 5, 1, 5], 13 / 126, PatternStatus.emerging);
    });

    test('bate com a conta exata em até 90 dias', () {
      expectFisher(
        [20, 30, 20, 60],
        3401216720497 / 1260901637186766,
        PatternStatus.consistent,
      );
      expectFisher(
        [18, 40, 11, 50],
        4129570079647 / 227375705066466,
        PatternStatus.consistent,
      );
      expectFisher([9, 15, 4, 15], 26503 / 380190, PatternStatus.emerging);
      // 1 / C(90, 45): se os fatoriais estourassem, daria NaN ou zero.
      expectFisher(
        [45, 45, 0, 45],
        9.631367008821953e-27,
        PatternStatus.consistent,
        tolerance: 1e-37,
      );
    });

    test('valor exato no limite conta para dentro', () {
      expectFisher([1, 5, 0, 20], 1 / 5, PatternStatus.emerging);
      expectFisher([1, 3, 0, 57], 1 / 20, PatternStatus.consistent);
    });

    test('20 pontos exatos bastam, mesmo com o arredondamento do double', () {
      expect(1 - 8 / 10, lessThan(patternMinRateGap));
      expectFisher([21, 21, 8, 10], 3 / 31, PatternStatus.emerging);
    });

    test('p baixo com menos de 20 pontos não é padrão', () {
      final f = shortSleep(table(45, 45, 37, 45));
      expect(f.pValue, lessThan(patternConsistentMaxQ));
      expect(f.status, PatternStatus.noDifference);
    });
  });

  group('várias comparações ao mesmo tempo', () {
    /// [t] na regra de noite curta, com [others] comparações sem diferença.
    PatternStatus statusWith(List<int> t, {required int others}) {
      final rows = table(t[0], t[1], t[2], t[3]);
      final report = analyze(
        moods: [for (final r in rows) mood(r.back, hard: r.hit)],
        nights: [
          for (final r in rows) night(r.back, hours: r.factor ? 5 : 6.5),
        ],
        recovery: [
          for (final (i, r) in rows.indexed)
            DailyRecoverySnapshot(
              date: dayBack(r.back),
              steps: others > 0 ? (i.isEven ? 1000 : 8000) : null,
              hrvMs: others > 1 ? (i % 3 == 0 ? 30 : 50) : null,
            ),
        ],
      );
      final tested = report.findings.where(
        (f) => f.status != PatternStatus.tooFewDays,
      );
      expect(tested, hasLength(others + 1));
      return find(report, PatternRule.shortSleepHardDay)!.status;
    }

    test('o mesmo resultado vale menos quando há mais comparações', () {
      // p = 13/126, cerca de 0,103.
      const t = [4, 5, 1, 5];
      expect(statusWith(t, others: 0), PatternStatus.emerging);
      expect(statusWith(t, others: 1), PatternStatus.noDifference);
      expect(statusWith(t, others: 2), PatternStatus.noDifference);
    });

    test('dados sem relação nenhuma quase nunca viram padrão', () {
      final random = Random(7);
      const runs = 400;
      var shown = 0;
      var consistent = 0;
      for (var run = 0; run < runs; run++) {
        final report = analyze(
          moods: [
            for (var back = 1; back <= 30; back++)
              checkIn(
                back,
                valence: 1 + random.nextInt(5),
                focus: FocusState.values[random.nextInt(4)],
                overload: random.nextInt(4) == 0,
                intake: {
                  if (random.nextInt(4) == 0) IntakeTag.alcohol,
                  if (random.nextInt(2) == 0) IntakeTag.caffeine,
                },
              ),
          ],
          nights: [
            for (var back = 0; back <= 30; back++)
              night(
                back,
                hours: 4.5 + random.nextDouble() * 4,
                rem: 40 + random.nextInt(80),
              ),
          ],
          recovery: [
            for (var back = 1; back <= 30; back++)
              DailyRecoverySnapshot(
                date: dayBack(back),
                hrvMs: 25 + random.nextDouble() * 30,
                steps: 1500 + random.nextInt(6000),
                exerciseMinutes: random.nextInt(45).toDouble(),
                timeInDaylightMinutes: random.nextInt(45).toDouble(),
                avgEnvironmentalDb: 55 + random.nextInt(25).toDouble(),
              ),
          ],
        );
        if (report.patterns.isNotEmpty) shown++;
        if (report.patterns.any((f) => f.status == PatternStatus.consistent)) {
          consistent++;
        }
      }
      expect(shown / runs, lessThan(0.20));
      expect(consistent / runs, lessThan(0.05));
    });
  });

  group('dia do Lumen', () {
    test('vários check-ins no mesmo dia contam uma vez', () {
      final rows = table(5, 5, 0, 5);
      final report = analyze(
        moods: [
          for (final r in rows)
            for (final hour in const [9, 15, 21])
              checkIn(
                r.back,
                hour: hour,
                focus: r.hit && hour == 15
                    ? FocusState.paralyzed
                    : FocusState.scattered,
              ),
        ],
        nights: [
          for (final r in rows) night(r.back, hours: r.factor ? 5 : 6.5),
        ],
      );
      expect(report.checkInDays, 10);
      expectCounts(find(report, PatternRule.shortSleepHardDay), 5, 5, 0, 5);
    });

    test('check-in de madrugada conta no dia anterior', () {
      // Trava à 01:30 do dia 19, antes de dormir: é o dia 18, depois da noite
      // curta que terminou no dia 18.
      final report = analyze(
        moods: [
          checkIn(
            2,
            at: DateTime(2026, 11, 19, 1, 30),
            focus: FocusState.paralyzed,
          ),
        ],
        nights: [night(2, hours: 5), night(1, hours: 8)],
      );
      expect(report.checkInDays, 1);
      expectCounts(find(report, PatternRule.shortSleepHardDay), 1, 1, 0, 0);
    });

    test('o período corta dias antigos e dias depois de hoje', () {
      final report = analyze(
        moods: [
          for (final back in const [-1, 0, 13, 14, 40]) mood(back, hard: true),
        ],
        nights: [
          for (final back in const [-1, 0, 13, 14, 40]) night(back, hours: 5),
        ],
        periodDays: 14,
      );
      expect(report.periodDays, 14);
      expect(report.checkInDays, 2);
      expectCounts(find(report, PatternRule.shortSleepHardDay), 2, 2, 0, 0);
    });
  });

  group('leituras que faltam', () {
    test('passos, exercício e luz de hoje ficam fora; HRV e som entram', () {
      final report = analyze(
        moods: [checkIn(0), checkIn(1)],
        recovery: [
          for (final back in const [0, 1])
            DailyRecoverySnapshot(
              date: dayBack(back),
              steps: back == 0 ? 200 : 9000,
              exerciseMinutes: 30,
              timeInDaylightMinutes: 45,
              hrvMs: 50,
              avgEnvironmentalDb: 55,
            ),
        ],
      );
      expect(report.checkInDays, 2);
      expectCounts(find(report, PatternRule.movementHardDay), 0, 0, 0, 1);
      expectCounts(find(report, PatternRule.exerciseGoodDay), 0, 1, 0, 0);
      expectCounts(find(report, PatternRule.daylightLowMood), 0, 0, 0, 1);
      expectCounts(find(report, PatternRule.hrvHardDay), 0, 0, 0, 2);
      expectCounts(find(report, PatternRule.noiseOverload), 0, 0, 0, 2);
    });

    test('noite sem REM medido não vira déficit de REM', () {
      expect(night(1, rem: 0, deep: 0).hasRemReading, isFalse);
      // Relógio que mede sono profundo e não mede REM.
      expect(night(1, rem: 0, deep: 50).hasRemReading, isFalse);
      expect(night(1, rem: 20, deep: 0).hasRemReading, isTrue);

      final report = analyze(
        moods: [
          mood(1, hard: true),
          checkIn(2, intake: const {IntakeTag.alcohol}),
        ],
        nights: [night(1, rem: 0, deep: 0), night(2, rem: 90)],
      );
      expectCounts(find(report, PatternRule.remHardDay), 0, 0, 0, 1);
      // A duração da noite foi lida, então a regra de horas usa as duas.
      expectCounts(find(report, PatternRule.shortSleepHardDay), 0, 0, 1, 2);
      expectCounts(find(report, PatternRule.alcoholRem), 0, 0, 0, 0);
    });

    test('dia sem a leitura do fator não entra em nenhum lado', () {
      final report = analyze(
        moods: [mood(1, hard: true), mood(2, hard: false)],
        recovery: [
          DailyRecoverySnapshot(date: dayBack(1), restingHeartRate: 60),
        ],
      );
      for (final f in report.findings) {
        expect(f.basedOnDays, 0, reason: f.rule.name);
        expect(f.status, PatternStatus.tooFewDays);
      }
      expect(report.watching, isEmpty);
    });

    test('dois registros da mesma noite: vale o de mais sono', () {
      for (final nights in [
        [night(1, hours: 1), night(1, hours: 8)],
        [night(1, hours: 8), night(1, hours: 1)],
      ]) {
        final report = analyze(moods: [mood(1, hard: false)], nights: nights);
        expectCounts(find(report, PatternRule.shortSleepHardDay), 0, 0, 0, 1);
      }
    });

    test('listas vazias não quebram', () {
      final report = analyze();
      expect(report.checkInDays, 0);
      expect(report.patterns, isEmpty);
      expect(report.watching, isEmpty);
      expect(report.exportable, isEmpty);
    });
  });

  group('regras que dependem da pessoa', () {
    test('sem ritmo no Perfil, hora de dormir e trabalho não aparecem', () {
      final moods = [mood(1, hard: true)];
      final nights = [night(1)];
      Set<PatternRule> rulesOf({String? sleepTime, List<int> work = const []}) {
        final report = analyze(
          moods: moods,
          nights: nights,
          sleepTime: sleepTime,
          workDays: work,
        );
        return {for (final f in report.findings) f.rule};
      }

      for (final sleepTime in const [null, '', '25:00']) {
        expect(
          rulesOf(sleepTime: sleepTime),
          isNot(contains(PatternRule.lateBedtimeHardDay)),
        );
      }
      expect(
        rulesOf(sleepTime: '23:00'),
        contains(PatternRule.lateBedtimeHardDay),
      );
      expect(rulesOf(), isNot(contains(PatternRule.workdayOverload)));
      expect(
        rulesOf(work: const [1, 2, 3, 4, 5, 6, 7]),
        isNot(contains(PatternRule.workdayOverload)),
      );
      expect(
        rulesOf(work: const [1, 3]),
        contains(PatternRule.workdayOverload),
      );
    });

    test('substância que a pessoa não marcou no período não aparece', () {
      final none = analyze(
        moods: [
          checkIn(1),
          checkIn(40, intake: const {IntakeTag.alcohol, IntakeTag.caffeine}),
        ],
      );
      expect(find(none, PatternRule.alcoholRem), isNull);
      expect(find(none, PatternRule.caffeineShortNight), isNull);

      final alcohol = analyze(
        moods: [
          checkIn(1, intake: const {IntakeTag.alcohol}),
        ],
      );
      expect(find(alcohol, PatternRule.alcoholRem), isNotNull);
      expect(find(alcohol, PatternRule.caffeineShortNight), isNull);
    });
  });

  group('hora da cafeína', () {
    PatternFinding caffeine(List<MoodEntry> moods) => find(
      analyze(moods: moods, nights: [night(1, hours: 5)]),
      PatternRule.caffeineShortNight,
    )!;
    const tag = {IntakeTag.caffeine};
    final nextMorning = DateTime(2026, 11, 19, 8);

    test('marcada de madrugada, antes de dormir, é cafeína à noite', () {
      final f = caffeine([
        checkIn(2, at: DateTime(2026, 11, 19, 1), intake: tag),
      ]);
      expectCounts(f, 1, 1, 0, 0);
    });

    test('marcada só de manhã fica no lado sem cafeína à tarde', () {
      expectCounts(caffeine([checkIn(2, hour: 9, intake: tag)]), 0, 0, 1, 1);
    });

    test('fechamento feito na manhã seguinte não diz a hora: dia fora', () {
      final closing = checkIn(2, at: nextMorning, intake: tag, closing: true);
      expectCounts(caffeine([closing]), 0, 0, 0, 0);
      // Nem com café marcado de manhã: pode ter havido outro à tarde.
      expectCounts(
        caffeine([checkIn(2, hour: 9, intake: tag), closing]),
        0,
        0,
        0,
        0,
      );
      // Com marcação à tarde, a hora é conhecida.
      expectCounts(
        caffeine([checkIn(2, hour: 16, intake: tag), closing]),
        1,
        1,
        0,
        0,
      );
    });

    test('fechamento à noite no mesmo dia também não diz a hora do café', () {
      final closing = checkIn(2, hour: 22, intake: tag, closing: true);
      expectCounts(caffeine([closing]), 0, 0, 0, 0);
    });

    test('fechamento da manhã seguinte sem cafeína não tira o dia', () {
      final f = caffeine([
        checkIn(2, hour: 9, intake: tag),
        checkIn(2, at: nextMorning, closing: true),
      ]);
      expectCounts(f, 0, 0, 1, 1);
    });

    test('álcool marcado no fechamento da manhã vale para o dia fechado', () {
      final report = analyze(
        moods: [
          checkIn(
            2,
            at: nextMorning,
            intake: const {IntakeTag.alcohol},
            closing: true,
          ),
        ],
        nights: [night(1, rem: 40)],
      );
      expectCounts(find(report, PatternRule.alcoholRem), 1, 1, 0, 0);
    });
  });

  group('ordem e export', () {
    test('consistentes, iniciais, sem diferença e poucos dias', () {
      // Noite curta: 6/6 e 0/6. Passos: 3/3 e 3/9, p = 1/11. HRV sem ligação
      // com os dias difíceis. Luz do dia lida em 4 dias, som em 5.
      final report = analyze(
        moods: [
          for (var back = 1; back <= 12; back++) mood(back, hard: back <= 6),
        ],
        nights: [
          for (var back = 1; back <= 12; back++)
            night(back, hours: back <= 6 ? 5 : 6.5),
        ],
        recovery: [
          for (var back = 1; back <= 12; back++)
            DailyRecoverySnapshot(
              date: dayBack(back),
              steps: back <= 3 ? 1000 : 8000,
              hrvMs: back.isEven ? 30 : 50,
              timeInDaylightMinutes: back <= 4 ? 60 : null,
              avgEnvironmentalDb: back <= 5 ? 50 : null,
            ),
        ],
      );

      expect(report.findings.take(4).map((f) => f.rule), [
        PatternRule.shortSleepHardDay,
        PatternRule.movementHardDay,
        PatternRule.hrvHardDay,
        // Doze dias lidos, todos de um lado só: poucos dias para comparar.
        PatternRule.remHardDay,
      ]);
      expect(report.findings.take(4).map((f) => f.status), [
        PatternStatus.consistent,
        PatternStatus.emerging,
        PatternStatus.noDifference,
        PatternStatus.tooFewDays,
      ]);
      expect(report.findings.skip(3).map((f) => (f.rule, f.basedOnDays)), [
        (PatternRule.remHardDay, 12),
        (PatternRule.goodSleepGoodDay, 12),
        (PatternRule.exerciseGoodDay, 12),
        (PatternRule.noiseOverload, 5),
        (PatternRule.daylightLowMood, 4),
      ]);
      expect(report.patterns.map((f) => f.rule), [
        PatternRule.shortSleepHardDay,
        PatternRule.movementHardDay,
      ]);
    });

    test('empate de p: a maior diferença vem antes', () {
      // 3/5 e 0/5 contra 3/3 e 2/7: as duas tabelas têm p = 1/12.
      final sleep = table(3, 5, 0, 5);
      final noise = table(3, 3, 2, 7);
      final report = analyze(
        moods: [
          for (var i = 0; i < 10; i++)
            checkIn(
              i + 1,
              focus: sleep[i].hit ? FocusState.paralyzed : FocusState.scattered,
              overload: noise[i].hit,
            ),
        ],
        nights: [
          for (final r in sleep) night(r.back, hours: r.factor ? 5 : 6.5),
        ],
        recovery: [
          for (final r in noise)
            DailyRecoverySnapshot(
              date: dayBack(r.back),
              avgEnvironmentalDb: r.factor ? 80 : 50,
            ),
        ],
      );
      expect(report.patterns.map((f) => f.rule), [
        PatternRule.noiseOverload,
        PatternRule.shortSleepHardDay,
      ]);
      expect(report.patterns.first.pValue, report.patterns.last.pValue);
    });

    test('álcool e cafeína aparecem no app e ficam fora do export', () {
      final rows = table(6, 6, 0, 6);
      final report = analyze(
        moods: [
          for (final r in rows)
            checkIn(
              r.back,
              hour: 16,
              focus: r.hit ? FocusState.paralyzed : FocusState.scattered,
              intake: r.factor
                  ? const {IntakeTag.alcohol, IntakeTag.caffeine}
                  : const {},
            ),
        ],
        nights: [
          for (final r in rows)
            night(r.back - 1, hours: r.hit ? 5 : 6.5, rem: r.hit ? 40 : 90),
        ],
        recovery: [
          for (final r in rows)
            DailyRecoverySnapshot(
              date: dayBack(r.back),
              steps: r.factor ? 1000 : 8000,
            ),
        ],
      );
      expect(
        report.patterns.map((f) => f.rule),
        containsAll([PatternRule.alcoholRem, PatternRule.caffeineShortNight]),
      );
      final exported = report.exportable.map((f) => f.rule);
      expect(exported, contains(PatternRule.movementHardDay));
      expect(exported, isNot(contains(PatternRule.alcoholRem)));
      expect(exported, isNot(contains(PatternRule.caffeineShortNight)));
    });
  });
}
