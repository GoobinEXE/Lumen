import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../app/lumen_shell.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/localization/l10n_labels.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/widgets/async_placeholders.dart';
import '../../routine_mood/domain/mood_entry.dart';
import '../domain/energy_filter.dart';
import '../domain/energy_period.dart';
import '../domain/energy_report.dart';
import 'energy_level_panel.dart';
import 'energy_style.dart';

/// Moldura de um bloco da tela.
class EnergyModuleCard extends StatelessWidget {
  const EnergyModuleCard({
    super.key,
    required this.title,
    required this.child,
    this.hint,
  });

  final String title;
  final String? hint;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassSurface(
      padding: const EdgeInsets.all(AppSpacing.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: theme.textTheme.titleMedium),
          ),
          if (hint case final hint?) ...[
            const SizedBox(height: 2),
            Text(hint, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

List<EnergySeries> _levelSeries(EnergyFilter filter) => [
  for (final series in [EnergySeries.energy, EnergySeries.focus])
    if (filter.shows(series)) series,
];

LevelStats? _statsOf(EnergyGroup group, EnergySeries series) =>
    series == EnergySeries.energy ? group.energy : group.focus;

/// Médias, comparação com o período anterior e melhor e pior parte do dia.
class EnergySummary extends StatelessWidget {
  const EnergySummary({
    super.key,
    required this.report,
    required this.filter,
    required this.l10n,
  });

  final EnergyReport report;
  final EnergyFilter filter;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tiles = [
      for (final series in _levelSeries(filter)) _meanTile(theme, series),
    ];
    final extremes = report.dayPartExtremes;
    final showParts =
        report.period.kind != EnergyPeriodKind.day &&
        filter.shows(EnergySeries.energy);
    final sideBySide =
        tiles.length == 2 &&
        MediaQuery.sizeOf(context).width >= kNarrowBreakpoint &&
        MediaQuery.textScalerOf(context).scale(1) <= 1.3;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (sideBySide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: tiles[0]),
              const SizedBox(width: 16),
              Expanded(child: tiles[1]),
            ],
          )
        else
          for (final (index, tile) in tiles.indexed) ...[
            if (index > 0) const SizedBox(height: 14),
            tile,
          ],
        if (!report.canCompare) ...[
          const SizedBox(height: 12),
          Text(
            l10n.energyFocusCompareFew(EnergyReport.minToCompare),
            style: theme.textTheme.bodySmall,
          ),
        ],
        if (showParts) ...[
          const Divider(height: 28),
          if (extremes == null)
            Text(
              l10n.energyFocusPartsNone(EnergyReport.minPerDayPart),
              style: theme.textTheme.bodySmall,
            )
          else ...[
            _partRow(theme, l10n.energyFocusBestPart, extremes.best),
            const SizedBox(height: 10),
            _partRow(theme, l10n.energyFocusWorstPart, extremes.worst),
          ],
        ],
      ],
    );
  }

  Widget _meanTile(ThemeData theme, EnergySeries series) {
    final mean = _statsOf(report.all, series)!.mean;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SeriesLegend(
            series: series,
            label: series == EnergySeries.energy
                ? l10n.energyFocusMeanEnergy
                : l10n.energyFocusMeanFocus,
          ),
          const SizedBox(height: 4),
          Text(
            levelWord(l10n, series, mean),
            style: theme.textTheme.headlineSmall,
          ),
          Text(
            l10n.energyFocusMeanValue(formatLevel(l10n, mean)),
            style: theme.textTheme.bodySmall,
          ),
          if (report.canCompare)
            Text(
              _comparison(mean, _statsOf(report.previous, series)!.mean),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
        ],
      ),
    );
  }

  String _comparison(double now, double before) {
    // Pela casa decimal mostrada, para as contas baterem com o texto.
    final diff = (now * 10).round() - (before * 10).round();
    if (diff == 0) return l10n.energyFocusCompareSame;
    final text = formatLevel(l10n, diff.abs() / 10);
    return diff > 0
        ? l10n.energyFocusCompareUp(text)
        : l10n.energyFocusCompareDown(text);
  }

  Widget _partRow(ThemeData theme, String label, DayPart part) {
    final group = report.byDayPart[part]!;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          Text(
            '${dayPartLabel(l10n, part)} · '
            '${levelWord(l10n, EnergySeries.energy, group.energy!.mean)}',
            style: theme.textTheme.titleSmall,
          ),
          Text(
            l10n.energyFocusCheckInCount(group.count),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Uma linha por faixa de horas ou dia da semana, com a barra de cada série e
/// a palavra da média ao lado.
class EnergyGroupRows extends StatelessWidget {
  const EnergyGroupRows({
    super.key,
    required this.rows,
    required this.filter,
    required this.l10n,
  });

  final List<(String, EnergyGroup)> rows;
  final EnergyFilter filter;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = EnergyPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, (label, group)) in rows.indexed) ...[
          if (index > 0) const SizedBox(height: 14),
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  children: [
                    Text(label, style: theme.textTheme.titleSmall),
                    Text(
                      l10n.energyFocusCheckInCount(group.count),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                if (!group.isEmpty)
                  for (final series in _levelSeries(filter))
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Semantics(
                        label: seriesLabel(l10n, series),
                        child: _LevelRow(
                          series: series,
                          bar: ShareBar(
                            fraction: _statsOf(group, series)!.mean / 5,
                            color: palette.of(series),
                          ),
                          word: levelWord(
                            l10n,
                            series,
                            _statsOf(group, series)!.mean,
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Marcador, barra e nível em palavra. Com texto grande a palavra desce, para
/// não quebrar no meio.
class _LevelRow extends StatelessWidget {
  const _LevelRow({
    required this.series,
    required this.bar,
    required this.word,
  });

  final EnergySeries series;
  final Widget bar;
  final String word;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = Text(
      word,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurface,
      ),
    );
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    final row = Row(
      children: [
        SeriesKey(series),
        const SizedBox(width: 8),
        Expanded(flex: 5, child: bar),
        if (!large) ...[
          const SizedBox(width: 10),
          Expanded(flex: 4, child: text),
        ],
      ],
    );
    if (!large) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [row, text],
    );
  }
}

/// Barra horizontal de 0 a 1, reta na base e arredondada na ponta.
class ShareBar extends StatelessWidget {
  const ShareBar({super.key, required this.fraction, required this.color});

  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.horizontal(right: Radius.circular(4));
    return Container(
      height: 10,
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: radius,
      ),
      child: FractionallySizedBox(
        widthFactor: fraction.clamp(0.0, 1.0),
        child: DecoratedBox(
          decoration: BoxDecoration(color: color, borderRadius: radius),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// Quantos check-ins em cada estado de foco.
class EnergyFocusStates extends StatelessWidget {
  const EnergyFocusStates({
    super.key,
    required this.report,
    required this.l10n,
  });

  final EnergyReport report;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = EnergyPalette.of(context).focus;
    final total = report.all.count;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Na ordem do eixo, de cima para baixo.
        for (final (index, state) in const [
          FocusState.hyperfocus,
          FocusState.focused,
          FocusState.scattered,
          FocusState.paralyzed,
        ].indexed) ...[
          if (index > 0) const SizedBox(height: 12),
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        state.label(l10n),
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      l10n.energyFocusStateCount(
                        report.focusCounts[state]!,
                        (report.focusCounts[state]! / total * 100).round(),
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ShareBar(
                  fraction: report.focusCounts[state]! / total,
                  color: color,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Sono da noite anterior e energia do dia, só com dados lidos.
class EnergySleepModule extends StatefulWidget {
  const EnergySleepModule({
    super.key,
    required this.days,
    required this.period,
    required this.loading,
    required this.failed,
    required this.l10n,
    required this.onOpenDay,
  });

  final List<SleepEnergyDay> days;
  final EnergyPeriod period;
  final bool loading;
  final bool failed;
  final AppLocalizations l10n;
  final ValueChanged<DateTime> onOpenDay;

  @override
  State<EnergySleepModule> createState() => _EnergySleepModuleState();
}

class _EnergySleepModuleState extends State<EnergySleepModule> {
  DateTime? _selected;

  AppLocalizations get _l10n => widget.l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    if (widget.loading) return const SlotSkeleton(height: 120, bars: 3);
    if (widget.failed || widget.days.isEmpty) {
      return Text(
        widget.failed
            ? _l10n.energyFocusSleepError
            : _l10n.energyFocusSleepEmpty,
        style: theme.textTheme.bodyMedium,
      );
    }
    final selected = widget.days
        .where((day) => day.day == _selected)
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.period.kind == EnergyPeriodKind.day)
          _values(theme, widget.days.single)
        else ...[
          Semantics(
            label:
                '${_l10n.energyFocusModuleSleep}. '
                '${_l10n.energyFocusSleepDays(widget.days.length)}',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: LayoutBuilder(builder: _scatter),
            ),
          ),
          Center(child: AxisLabel(_l10n.energyFocusSleepSlept)),
          const SizedBox(height: 8),
          Text(
            _l10n.energyFocusSleepDays(widget.days.length),
            style: theme.textTheme.bodySmall,
          ),
          if (selected != null) ...[
            const SizedBox(height: 10),
            Text(
              capitalize(
                DateFormat.MMMEd(_l10n.localeName).format(selected.day),
              ),
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            _values(theme, selected),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: ink),
                onPressed: () => widget.onOpenDay(selected.day),
                child: Text(_l10n.energyFocusOpenDay),
              ),
            ),
          ],
        ],
        const SizedBox(height: 4),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, kMinTapTarget),
              padding: EdgeInsets.zero,
              foregroundColor: ink,
            ),
            onPressed: () => openPatternsScreen(context),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: Text(_l10n.patternsScreenTitle)),
                const Icon(AppIcons.chevron, size: 20),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _values(ThemeData theme, SleepEnergyDay day) {
    final style = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurface,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_l10n.energyFocusSleepSlept}: '
          '${formatSleepHours(_l10n, day.sleepHours)}',
          style: style,
        ),
        Text(
          '${_l10n.energyFocusMeanEnergy}: '
          '${levelWord(_l10n, EnergySeries.energy, day.energy)}',
          style: style,
        ),
      ],
    );
  }

  Widget _scatter(BuildContext context, BoxConstraints box) {
    final palette = EnergyPalette.of(context);
    final words = levelWords(_l10n, EnergySeries.energy);
    final axisWidth = axisWidthFor(context, words.values, box.maxWidth);
    final hours = widget.days.map((day) => day.sleepHours);
    // Uma hora de folga de cada lado, para o ponto não encostar na borda.
    final minX = math.max(0, hours.reduce(math.min).floor() - 1).toDouble();
    final maxX = (hours.reduce(math.max).ceil() + 1).toDouble();
    const height = 200.0;
    final bottom = axisTextStyle(context).fontSize! * 1.3 + 8;
    final plot = Size(box.maxWidth - axisWidth, height - bottom);

    Offset place(SleepEnergyDay day) => Offset(
      axisWidth + (day.sleepHours - minX) / (maxX - minX) * plot.width,
      (5.5 - day.energy) / 5 * plot.height,
    );

    return GestureDetector(
      key: const Key('energy-sleep-chart'),
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) {
        final nearest = widget.days.reduce(
          (a, b) =>
              (place(a) - details.localPosition).distance <=
                  (place(b) - details.localPosition).distance
              ? a
              : b,
        );
        setState(() => _selected = nearest.day);
      },
      child: SizedBox(
        height: height,
        child: RepaintBoundary(
          child: ScatterChart(
            duration: Duration.zero,
            ScatterChartData(
              minX: minX,
              maxX: maxX,
              minY: 0.5,
              maxY: 5.5,
              scatterTouchData: ScatterTouchData(enabled: false),
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: 1,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: palette.grid, strokeWidth: 1),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 1,
                    reservedSize: axisWidth,
                    getTitlesWidget: (value, meta) =>
                        value != value.roundToDouble()
                        ? const SizedBox.shrink()
                        : SideTitleWidget(
                            meta: meta,
                            space: 6,
                            child: SizedBox(
                              width: axisWidth - 6,
                              child: AxisLabel(
                                words[value.toInt()] ?? '',
                                align: TextAlign.end,
                              ),
                            ),
                          ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: maxX - minX > 6 ? 2 : 1,
                    reservedSize: bottom,
                    getTitlesWidget: (value, meta) => SideTitleWidget(
                      meta: meta,
                      space: 6,
                      child: AxisLabel(
                        _l10n.energyFocusHours('${value.toInt()}'),
                      ),
                    ),
                  ),
                ),
              ),
              scatterSpots: [
                for (final day in widget.days)
                  ScatterSpot(
                    day.sleepHours,
                    day.energy,
                    dotPainter: FlDotCirclePainter(
                      radius: day.day == _selected ? 7 : 5,
                      // Dias iguais se sobrepõem: o tom mais forte mostra.
                      color: palette.energy.withValues(
                        alpha: day.day == _selected ? 1 : 0.65,
                      ),
                      strokeWidth: 1.5,
                      strokeColor: palette.surface,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Uma linha da lista de check-ins.
class EnergyCheckInRow extends StatelessWidget {
  const EnergyCheckInRow({
    super.key,
    required this.entry,
    required this.filter,
    required this.showDate,
    required this.l10n,
    required this.onTap,
  });

  final MoodEntry entry;
  final EnergyFilter filter;
  final bool showDate;
  final AppLocalizations l10n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final time = DateFormat.Hm(l10n.localeName).format(entry.timestamp);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: GlassSurface(
          onTap: onTap,
          borderRadius: AppRadii.input,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.card,
            vertical: 10,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      showDate
                          ? l10n.homeEntryOnDate(
                              DateFormat.MMMEd(
                                l10n.localeName,
                              ).format(entry.day),
                              time,
                            )
                          : time,
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (_levelSeries(filter).isEmpty)
                          entry.valenceLabel(l10n),
                        if (filter.shows(EnergySeries.energy))
                          '${l10n.energyCurveLegendEnergy}: '
                              '${entry.energy.label(l10n)}',
                        if (filter.shows(EnergySeries.focus))
                          '${l10n.energyCurveLegendFocus}: '
                              '${entry.focus.label(l10n)}',
                      ].join(' · '),
                      style: theme.textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                AppIcons.chevron,
                size: 20,
                color: AppColors.mutedText(isDark),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
