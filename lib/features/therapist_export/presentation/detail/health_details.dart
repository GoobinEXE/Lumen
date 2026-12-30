import 'package:flutter/material.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../../core/time/civil_day.dart';
import '../../../../integrations/health/models/daily_recovery_snapshot.dart';
import '../../../../integrations/health/models/sleep_record.dart';
import '../../../sleep_analytics/domain/pattern_finding.dart';
import '../../../sleep_analytics/presentation/patterns_finding_card.dart';
import '../../domain/period_detail.dart';
import '../../domain/period_export_stats.dart';
import '../../service/export_number_format.dart';
import 'day_charts.dart';
import 'detail_parts.dart';

const double _sixHours = 6;

/// Sono: média, noites curtas, barras por noite e a tabela.
List<Widget> sleepDetail(
  BuildContext context, {
  required AppLocalizations l10n,
  required List<SleepRecord> records,
  required PeriodExportStats stats,
  required List<DateTime> days,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final ink = Theme.of(context).colorScheme.onSurface;
  final colors = sleepStageColors(isDark);
  final byDay = sleepByDay(records);
  final stages = {
    for (final entry in byDay.entries)
      entry.key: SleepStageHours.of(entry.value),
  };
  bool any(double Function(SleepStageHours s) of) =>
      stages.values.any((s) => of(s) > 0);
  final remNights = records.where((r) => r.hasRemReading).length;
  final avgRem = stats.avgRemHours;
  String hours(double value) =>
      l10n.sleepHoursValue(formatExportHours(value, l10n.localeName));
  String stage(Duration value) => value > Duration.zero
      ? SleepRecord.formatDuration(value)
      : l10n.exportNoValue;
  final sorted = [...records]..sort((a, b) => b.date.compareTo(a.date));

  return [
    SliverToBoxAdapter(
      child: DetailStats(
        stats: [
          (l10n.clinicalDetailAverage, hours(stats.avgSleepHours)),
          (
            l10n.clinicalDetailUnder6h,
            l10n.clinicalDetailNightsCount(stats.deficitNights),
          ),
          (l10n.clinicalDetailNightsRead, '${stats.sleepNights}'),
          if (avgRem != null) (l10n.clinicalDetailRemAverage, hours(avgRem)),
        ],
        note: l10n.clinicalDetailRemNote(remNights),
      ),
    ),
    SliverToBoxAdapter(
      child: DetailCard(
        title: l10n.clinicalDetailByNight,
        children: [
          DayBars(
            l10n: l10n,
            title: l10n.clinicalDetailByNight,
            days: days,
            threshold: _sixHours,
            values: [
              for (final day in days)
                switch (stages[day]) {
                  null => null,
                  final s => [s.deep, s.rem, s.light, s.unstaged],
                },
            ],
            colors: [colors.deep, colors.rem, colors.light, colors.unstaged],
            describe: (day) {
              final night = byDay[day];
              if (night == null) return l10n.clinicalDetailNoReading;
              return [
                SleepRecord.formatDuration(night.totalSleep),
                for (final (label, value) in [
                  (l10n.stageDeep, night.deepSleep),
                  (l10n.stageRem, night.remSleep),
                  (l10n.stageLight, night.lightSleep),
                ])
                  if (value > Duration.zero)
                    '$label ${SleepRecord.formatDuration(value)}',
              ].join(' · ');
            },
          ),
          DetailLegend(
            items: [
              if (any((s) => s.deep))
                (colors.deep, DetailMark.solid, l10n.stageDeep),
              if (any((s) => s.rem))
                (colors.rem, DetailMark.solid, l10n.stageRem),
              if (any((s) => s.light))
                (colors.light, DetailMark.solid, l10n.stageLight),
              if (any((s) => s.unstaged))
                (
                  colors.unstaged,
                  DetailMark.solid,
                  l10n.clinicalDetailUnstaged,
                ),
              (ink, DetailMark.dashedLine, l10n.clinicalDetailSixHourLine),
            ],
          ),
        ],
      ),
    ),
    DayTableSliver(
      l10n: l10n,
      title: l10n.clinicalDetailNights,
      columns: [
        l10n.clinicalDetailColBed,
        l10n.clinicalDetailColWake,
        l10n.clinicalDetailColTotal,
        l10n.stageRem,
        l10n.stageDeep,
      ],
      rows: [
        for (final r in sorted)
          (
            day: civilDay(r.date),
            cells: [
              detailTimeLabel(l10n, r.bedtime),
              detailTimeLabel(l10n, r.wakeTime),
              SleepRecord.formatDuration(r.totalSleep),
              stage(r.remSleep),
              stage(r.deepSleep),
            ],
          ),
      ],
    ),
  ];
}

/// HRV e FC de repouso, cada uma no seu gráfico e na sua escala.
List<Widget> hrvDetail({
  required AppLocalizations l10n,
  required List<DailyRecoverySnapshot> readings,
  required PeriodExportStats stats,
  required List<DateTime> days,
  required String hrvLabel,
}) {
  final byDay = recoveryByDay(readings);
  String ms(double? v) => v == null
      ? l10n.clinicalDetailNoReading
      : l10n.unitMilliseconds(v.toStringAsFixed(0));
  String bpm(double? v) => v == null
      ? l10n.clinicalDetailNoReading
      : l10n.clinicalDetailBpm(v.toStringAsFixed(0));
  String cell(double? v) => v == null ? l10n.exportNoValue : '${v.round()}';
  final avgHrv = stats.avgHrv;
  final avgRest = stats.avgRestingHeartRate;
  final sorted = [...readings]..sort((a, b) => b.date.compareTo(a.date));

  return [
    SliverToBoxAdapter(
      child: DetailStats(
        stats: [
          if (avgHrv != null) (l10n.weeklyCardRecoveryHrv, ms(avgHrv)),
          if (avgRest != null) (l10n.clinicalDetailRestingHr, bpm(avgRest)),
          (l10n.clinicalDetailDays, '${readings.length}'),
        ],
      ),
    ),
    if (avgHrv != null)
      SliverToBoxAdapter(
        child: DetailCard(
          title: '$hrvLabel · ms',
          children: [
            DayLine(
              l10n: l10n,
              title: hrvLabel,
              days: days,
              values: [for (final d in days) byDay[d]?.hrvMs],
              describe: (d) => ms(byDay[d]?.hrvMs),
            ),
          ],
        ),
      ),
    if (avgRest != null)
      SliverToBoxAdapter(
        child: DetailCard(
          title: '${l10n.clinicalDetailRestingHr} · bpm',
          children: [
            DayLine(
              l10n: l10n,
              title: l10n.clinicalDetailRestingHr,
              days: days,
              values: [for (final d in days) byDay[d]?.restingHeartRate],
              describe: (d) => bpm(byDay[d]?.restingHeartRate),
            ),
          ],
        ),
      ),
    DayTableSliver(
      l10n: l10n,
      title: l10n.clinicalDetailDays,
      columns: ['HRV (ms)', '${l10n.clinicalDetailRestingHrShort} (bpm)'],
      rows: [
        for (final r in sorted)
          (
            day: civilDay(r.date),
            cells: [cell(r.hrvMs), cell(r.restingHeartRate)],
          ),
      ],
    ),
  ];
}

/// Os padrões que o card pode mostrar: álcool e cafeína ficam em Seus
/// padrões.
List<Widget> patternsDetail({
  required AppLocalizations l10n,
  required PatternReport report,
}) {
  final findings = report.exportable;
  return [
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(l10n.patternsExportPeriod(report.periodDays)),
      ),
    ),
    SliverList.separated(
      itemCount: findings.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) =>
          PatternFindingCard(finding: findings[i], l10n: l10n),
    ),
  ];
}
