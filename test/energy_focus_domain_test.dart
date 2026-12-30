import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/time/civil_day.dart';
import 'package:noa/features/energy_curve/data/energy_view_prefs.dart';
import 'package:noa/features/energy_curve/domain/energy_filter.dart';
import 'package:noa/features/energy_curve/domain/energy_period.dart';
import 'package:noa/features/energy_curve/domain/energy_report.dart';
import 'package:noa/features/energy_curve/domain/energy_view.dart';
import 'package:noa/features/routine_mood/domain/mood_entry.dart';
import 'package:shared_preferences/shared_preferences.dart';

var _ids = 0;

MoodEntry checkIn(
  DateTime at, {
  EnergyLevel energy = EnergyLevel.balanced,
  FocusState focus = FocusState.focused,
  bool overload = false,
  bool medication = false,
  bool closing = false,
  DateTime? day,
}) => MoodEntry(
  id: 'e${_ids++}',
  timestamp: at,
  valence: 3,
  energy: energy,
  focus: focus,
  sensoryOverload: overload,
  tookMedication: medication,
  isDayClosing: closing,
  assignedDay: day,
);

void main() {
  group('EnergyPeriod', () {
    test('mês tem os dias do calendário, inclusive fevereiro e bissexto', () {
      expect(EnergyPeriod.month(DateTime(2026, 2, 10)).length, 28);
      expect(EnergyPeriod.month(DateTime(2028, 2, 10)).length, 29);
      expect(EnergyPeriod.month(DateTime(2026, 11, 30)).length, 30);
      expect(EnergyPeriod.month(DateTime(2026, 12, 31)).length, 31);
      final march = EnergyPeriod.month(DateTime(2026, 3, 31));
      expect(march.previous, EnergyPeriod.month(DateTime(2026, 2)));
      expect(
        EnergyPeriod.month(DateTime(2026, 1, 5)).previous.start,
        DateTime(2025, 12),
      );
    });

    test('semana começa no dia da pessoa', () {
      final wednesday = DateTime(2026, 12, 30);
      expect(EnergyPeriod.week(wednesday).start, DateTime(2026, 12, 28));
      final sunday = EnergyPeriod.week(
        wednesday,
        firstWeekday: DateTime.sunday,
      );
      expect(sunday.start, DateTime(2026, 12, 27));
      expect(sunday.end, DateTime(2027, 1, 2));
      expect(sunday.previous.start, DateTime(2026, 12, 20));
    });

    test('não avança além de hoje', () {
      final today = DateTime(2026, 12, 28);
      final day = EnergyPeriod.day(today);
      expect(day.canGoNext(today), isFalse);
      expect(day.next(today), day);
      expect(day.previous.next(today), day);
      // O intervalo escolhido encosta em hoje e mantém o tamanho.
      final custom = EnergyPeriod.custom(
        DateTime(2026, 12, 11),
        DateTime(2026, 12, 20),
      ).next(today);
      expect(custom.end, today);
      expect(custom.length, 10);
    });

    test('intervalo escolhido para em 90 dias', () {
      final period = EnergyPeriod.custom(DateTime(2026), DateTime(2026, 12));
      expect(period.length, EnergyPeriod.maxCustomDays);
    });
  });

  group('EnergyReport', () {
    test('madrugada conta no dia do Lumen e dia sem check-in é lacuna', () {
      final report = EnergyReport.build(
        period: EnergyPeriod.custom(
          DateTime(2026, 12, 20),
          DateTime(2026, 12, 22),
        ),
        checkIns: [
          checkIn(DateTime(2026, 12, 20, 9), energy: EnergyLevel.drained),
          checkIn(
            DateTime(2026, 12, 21, 1),
            energy: EnergyLevel.hyper,
            day: DateTime(2026, 12, 20),
          ),
          checkIn(DateTime(2026, 12, 22, 9)),
        ],
      );
      expect(report.days.map((d) => d.group.count), [2, 0, 1]);
      final first = report.days.first.group.energy!;
      expect((first.mean, first.min, first.max), (3, 1, 5));
      expect(report.days[1].group.energy, isNull);
      expect(report.byDayPart.keys, contains(DayPart.lateNight));
      // A madrugada fecha a lista de horas.
      expect(report.byHour.keys, [9, 0]);
    });

    test('fechamento do dia não entra', () {
      final report = EnergyReport.build(
        period: EnergyPeriod.day(DateTime(2026, 12, 20)),
        checkIns: [
          checkIn(DateTime(2026, 12, 20, 22), closing: true),
          checkIn(DateTime(2026, 12, 20, 9)),
        ],
      );
      expect(report.totalInPeriod, 1);
      expect(report.all.count, 1);
    });

    test('filtros combinam e o total do período continua inteiro', () {
      final entries = [
        checkIn(DateTime(2026, 12, 20, 9), medication: true),
        checkIn(DateTime(2026, 12, 20, 9, 30), overload: true),
        checkIn(DateTime(2026, 12, 20, 15), medication: true),
        checkIn(DateTime(2026, 12, 20, 20)),
      ];
      EnergyReport build(EnergyFilter filter) => EnergyReport.build(
        period: EnergyPeriod.day(DateTime(2026, 12, 20)),
        checkIns: entries,
        filter: filter,
      );
      const none = EnergyFilter();
      expect(none.activeCount, 0);
      final morning = none.toggleDayPart(DayPart.morning);
      expect(build(morning).all.count, 2);
      final both = morning.withTookMedication(true);
      expect(both.activeCount, 2);
      expect(build(both).all.entries, [entries.first]);
      expect(build(both).totalInPeriod, 4);
      expect(build(none.withSensoryOverload(false)).all.count, 3);
      expect(build(both.withTookMedication(null)).all.count, 2);
      expect(morning.toggleDayPart(DayPart.morning).activeCount, 0);
    });

    test('compara com o período anterior só com amostra nos dois', () {
      List<MoodEntry> week(DateTime start, int count, EnergyLevel energy) => [
        for (var i = 0; i < count; i++)
          checkIn(start.add(Duration(days: i, hours: 10)), energy: energy),
      ];
      final period = EnergyPeriod.week(DateTime(2026, 12, 21));
      final now = week(DateTime(2026, 12, 21), 5, EnergyLevel.energized);
      final few = EnergyReport.build(
        period: period,
        checkIns: [...now, ...week(DateTime(2026, 12, 14), 4, EnergyLevel.low)],
      );
      expect(few.canCompare, isFalse);
      final enough = EnergyReport.build(
        period: period,
        checkIns: [...now, ...week(DateTime(2026, 12, 14), 5, EnergyLevel.low)],
      );
      expect(enough.canCompare, isTrue);
      expect(enough.previous.energy!.mean, 2);
    });

    test('melhor e pior parte do dia pedem três dias em cada', () {
      final entries = [
        for (var day = 1; day <= 3; day++) ...[
          checkIn(DateTime(2026, 12, day, 9), energy: EnergyLevel.energized),
          if (day < 3)
            checkIn(DateTime(2026, 12, day, 20), energy: EnergyLevel.low),
        ],
      ];
      final period = EnergyPeriod.month(DateTime(2026, 12));
      expect(
        EnergyReport.build(period: period, checkIns: entries).dayPartExtremes,
        isNull,
      );
      final extremes = EnergyReport.build(
        period: period,
        checkIns: [
          ...entries,
          checkIn(DateTime(2026, 12, 3, 20), energy: EnergyLevel.low),
        ],
      ).dayPartExtremes;
      expect(extremes, (best: DayPart.morning, worst: DayPart.evening));
    });

    test('energia e sono só com os dois dados', () {
      final report = EnergyReport.build(
        period: EnergyPeriod.week(DateTime(2026, 12, 21)),
        checkIns: [
          checkIn(DateTime(2026, 12, 21, 9)),
          checkIn(DateTime(2026, 12, 22, 9)),
        ],
      );
      final days = report.sleepEnergyDays({
        civilDayKey(DateTime(2026, 12, 22)): 6.5,
        civilDayKey(DateTime(2026, 12, 23)): 8,
      });
      expect(days.single.day, DateTime(2026, 12, 22));
      expect(days.single.sleepHours, 6.5);
    });

    test('mês cheio é agregado em poucos milissegundos', () {
      final entries = [
        for (var i = 0; i < 5000; i++)
          checkIn(DateTime(2026, 12, 1 + i % 31, i % 24, i % 60)),
      ];
      final watch = Stopwatch()..start();
      final report = EnergyReport.build(
        period: EnergyPeriod.month(DateTime(2026, 12)),
        checkIns: entries,
      );
      expect(report.all.count, 5000);
      expect(watch.elapsedMilliseconds, lessThan(500));
    });
  });

  group('EnergyView', () {
    test('módulo desconhecido some e módulo novo entra no fim', () {
      final view = EnergyView.fromMap(const {
        'order': ['checkIns', 'futuro', 'summary', 'checkIns'],
        'hidden': ['summary', 'futuro'],
        'period': 'ano',
      });
      expect(view.order.take(2), [EnergyModule.checkIns, EnergyModule.summary]);
      expect(view.order.toSet(), EnergyModule.values.toSet());
      expect(view.order.length, EnergyModule.values.length);
      expect(view.hidden, {EnergyModule.summary});
      expect(view.periodKind, EnergyPeriodKind.day);
    });

    test('guarda ordem, ocultos e período', () async {
      SharedPreferences.setMockInitialValues(const {});
      final prefs = await SharedPreferences.getInstance();
      expect(readEnergyView(prefs).hasDefaultModules, isTrue);
      final custom = EnergyPeriod.custom(
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 9),
      );
      await writeEnergyView(
        prefs,
        const EnergyView()
            .toggle(EnergyModule.sleep)
            .move(EnergyModule.checkIns, 0)
            .withPeriod(custom),
      );
      final read = readEnergyView(prefs);
      expect(read.order.first, EnergyModule.checkIns);
      expect(read.isVisible(EnergyModule.sleep), isFalse);
      expect(read.periodFor(DateTime(2026, 12, 28)), custom);
      expect(read.resetModules().hasDefaultModules, isTrue);
    });

    test('texto ilegível abre a tela padrão', () async {
      SharedPreferences.setMockInitialValues(const {
        energyViewKey: '{quebrado',
      });
      final prefs = await SharedPreferences.getInstance();
      expect(readEnergyView(prefs).hasDefaultModules, isTrue);
    });
  });
}
