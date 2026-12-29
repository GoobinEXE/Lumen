import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/time/civil_day.dart';
import '../../routine_mood/domain/mood_entry.dart';
import '../domain/energy_curve.dart';
import '../domain/energy_filter.dart';
import '../domain/energy_period.dart';
import '../domain/energy_report.dart';
import 'energy_level_panel.dart';
import 'energy_style.dart';

/// Gráfico principal. Energia e foco ficam em painéis separados, um embaixo do
/// outro e no mesmo eixo de tempo, porque cada nível tem palavras diferentes.
/// Tocar ou arrastar escolhe um ponto; o texto abaixo diz os valores.
class EnergyMainChart extends StatefulWidget {
  const EnergyMainChart({
    super.key,
    required this.report,
    required this.filter,
    required this.today,
    required this.l10n,
    required this.sleep,
    required this.sleepHours,
    required this.doseWindows,
    required this.doseDays,
    required this.onOpenDay,
    required this.onOpenCheckIn,
  });

  final EnergyReport report;
  final EnergyFilter filter;
  final DateTime today;
  final AppLocalizations l10n;
  final List<(DateTime, DateTime)> sleep;
  final Map<String, double> sleepHours;
  final List<(DateTime, DateTime)> doseWindows;
  final Set<String> doseDays;
  final ValueChanged<DateTime> onOpenDay;
  final ValueChanged<MoodEntry> onOpenCheckIn;

  @override
  State<EnergyMainChart> createState() => _EnergyMainChartState();
}

/// O texto de um ponto do gráfico.
class _Readout {
  const _Readout(this.title, this.rows);

  final String title;
  final List<(EnergySeries?, String)> rows;

  String get spoken => [title, for (final (_, text) in rows) text].join(', ');
}

class _EnergyMainChartState extends State<EnergyMainChart> {
  int? _selected;

  AppLocalizations get _l10n => widget.l10n;
  EnergyPeriod get _period => widget.report.period;
  bool get _isDay => _period.kind == EnergyPeriodKind.day;

  @override
  void didUpdateWidget(EnergyMainChart old) {
    super.didUpdateWidget(old);
    // O ponto escolhido é uma posição: com outros check-ins, seria outro.
    if (!identical(old.report, widget.report)) _selected = null;
  }

  int get _count =>
      _isDay ? widget.report.all.count : widget.report.days.length;

  double _xOf(int index) => _isDay
      ? hourOfDay(widget.report.all.entries[index].timestamp, _period.start)
      : index.toDouble();

  void _select(int? index) {
    if (index == _selected) return;
    setState(() => _selected = index);
  }

  void _selectNearest(double x) {
    var best = 0;
    for (var i = 1; i < _count; i++) {
      if ((_xOf(i) - x).abs() < (_xOf(best) - x).abs()) best = i;
    }
    _select(best);
  }

  _Readout _readout(int index) {
    final show = widget.filter.shows;
    if (_isDay) {
      final entry = widget.report.all.entries[index];
      return _Readout(DateFormat.Hm(_l10n.localeName).format(entry.timestamp), [
        for (final (series, level) in [
          (EnergySeries.energy, energyLevel(entry.energy)),
          (EnergySeries.focus, focusLevel(entry.focus)),
        ])
          if (show(series))
            (
              series,
              '${seriesLabel(_l10n, series)}: '
                  '${levelWord(_l10n, series, level)}',
            ),
        if (entry.sensoryOverload) (null, _l10n.sensoryOverloadChip),
      ]);
    }
    final day = widget.report.days[index];
    final key = civilDayKey(day.day);
    String level(EnergySeries series, LevelStats stats) {
      final word = levelWord(_l10n, series, stats.mean);
      final range = stats.min == stats.max
          ? ''
          : ' (${_l10n.energyFocusFromTo(levelWord(_l10n, series, stats.min), levelWord(_l10n, series, stats.max))})';
      return '${seriesLabel(_l10n, series)}: $word$range';
    }

    return _Readout(
      capitalize(DateFormat.MMMEd(_l10n.localeName).format(day.day)),
      [
        if (day.group.isEmpty)
          (null, _l10n.energyFocusNoCheckIn)
        else ...[
          if (show(EnergySeries.energy))
            (
              EnergySeries.energy,
              level(EnergySeries.energy, day.group.energy!),
            ),
          if (show(EnergySeries.focus))
            (EnergySeries.focus, level(EnergySeries.focus, day.group.focus!)),
          (null, _l10n.energyFocusCheckInCount(day.group.count)),
        ],
        if (show(EnergySeries.sleep))
          if (widget.sleepHours[key] case final hours?)
            (
              EnergySeries.sleep,
              '${_l10n.energyCurveLegendSleep}: '
                  '${formatSleepHours(_l10n, hours)}',
            ),
        if (show(EnergySeries.medication) && widget.doseDays.contains(key))
          (EnergySeries.medication, _l10n.energyFocusDoseTaken),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final levels = [
      for (final series in [EnergySeries.energy, EnergySeries.focus])
        if (widget.filter.shows(series)) series,
    ];
    final title = _isDay
        ? _l10n.energyFocusChartDay
        : _l10n.energyFocusChartRange;
    final selected = _selected;

    return GlassSurface(
      padding: const EdgeInsets.all(AppSpacing.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: theme.textTheme.titleMedium),
          ),
          if (!_isDay) ...[
            const SizedBox(height: 2),
            Text(
              _l10n.energyFocusChartRangeHint,
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 12),
          if (levels.isEmpty)
            Text(
              _l10n.energyFocusChartNoSeries,
              style: theme.textTheme.bodyMedium,
            )
          else ...[
            Semantics(
              container: true,
              label: '$title. ${formatPeriod(_l10n, _period, widget.today)}',
              value: selected == null
                  ? _l10n.energyFocusCheckInCount(widget.report.all.count)
                  : _readout(selected).spoken,
              increasedValue: _readout(_step(1)).spoken,
              decreasedValue: _readout(_step(-1)).spoken,
              onIncrease: () => _select(_step(1)),
              onDecrease: () => _select(_step(-1)),
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: LayoutBuilder(
                  builder: (context, box) => _plots(context, box, levels),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (selected == null)
              Text(
                _l10n.energyFocusChartTouch,
                style: theme.textTheme.bodySmall,
              )
            else
              _ReadoutView(
                readout: _readout(selected),
                actionLabel: _isDay
                    ? _l10n.energyFocusOpenCheckIn
                    : _l10n.energyFocusOpenDay,
                onAction: _isDay
                    ? () => widget.onOpenCheckIn(
                        widget.report.all.entries[selected],
                      )
                    : widget.report.days[selected].group.isEmpty
                    ? null
                    : () => widget.onOpenDay(widget.report.days[selected].day),
              ),
          ],
        ],
      ),
    );
  }

  int _step(int delta) {
    final selected = _selected;
    if (selected == null) return delta > 0 ? 0 : _count - 1;
    return (selected + delta).clamp(0, _count - 1);
  }

  Widget _plots(
    BuildContext context,
    BoxConstraints box,
    List<EnergySeries> levels,
  ) {
    final axisWidth = axisWidthFor(context, [
      for (final series in levels) ...levelWords(_l10n, series).values,
    ], box.maxWidth);
    final plotWidth = box.maxWidth - axisWidth;
    final view = _isDay ? _dayAxis() : _rangeAxis(context, plotWidth);
    final curve = _isDay
        ? buildDayEnergyCurve(
            day: _period.start,
            checkIns: widget.report.all.entries,
            sleep: widget.filter.shows(EnergySeries.sleep)
                ? widget.sleep
                : const [],
            doseWindows: widget.filter.shows(EnergySeries.medication)
                ? widget.doseWindows
                : const [],
          )
        : null;
    final selected = _selected;
    final selectedX = selected == null ? null : _xOf(selected);

    void pick(Offset position) {
      if (plotWidth <= 0) return;
      final ratio = ((position.dx - axisWidth) / plotWidth).clamp(0.0, 1.0);
      _selectNearest(view.minX + ratio * (view.maxX - view.minX));
    }

    final showSleepBars =
        !_isDay &&
        widget.filter.shows(EnergySeries.sleep) &&
        widget.report.days.any(
          (day) => widget.sleepHours.containsKey(civilDayKey(day.day)),
        );
    final showDoseDays =
        !_isDay &&
        widget.filter.shows(EnergySeries.medication) &&
        widget.report.days.any(
          (day) => widget.doseDays.contains(civilDayKey(day.day)),
        );
    // Muitos dias num celular: marcador menor para um não cobrir o outro.
    final radius = _isDay || plotWidth / _count >= 10 ? 4.0 : 2.5;

    return GestureDetector(
      key: const Key('energy-main-chart'),
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) => pick(details.localPosition),
      onHorizontalDragStart: (details) => pick(details.localPosition),
      onHorizontalDragUpdate: (details) => pick(details.localPosition),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final series in levels) ...[
            SeriesLegend(series: series, label: seriesLabel(_l10n, series)),
            const SizedBox(height: 4),
            LevelPanel(
              height: 176,
              minX: view.minX,
              maxX: view.maxX,
              axisWidth: axisWidth,
              words: levelWords(_l10n, series),
              markerRadius: radius,
              selectedX: selectedX,
              nowX: _isDay && _period.start == widget.today
                  ? hourOfDay(DateTime.now(), widget.today)
                  : null,
              sleepBands: curve?.sleepBands ?? const [],
              medicationBands: curve?.medicationBands ?? const [],
              bottomLabel: view.label,
              lines: [
                LevelLine(
                  series,
                  curve == null
                      ? _dayRuns(series)
                      : [
                          spotsOf(
                            series == EnergySeries.energy
                                ? curve.energy
                                : curve.focus,
                          ),
                        ],
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          if (curve != null)
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                if (curve.sleepBands.isNotEmpty)
                  SeriesLegend(
                    series: EnergySeries.sleep,
                    label: _l10n.energyCurveLegendSleep,
                  ),
                if (curve.medicationBands.isNotEmpty)
                  SeriesLegend(
                    series: EnergySeries.medication,
                    label: _l10n.energyCurveLegendMedication,
                  ),
              ],
            ),
          if (showSleepBars) ...[
            SeriesLegend(
              series: EnergySeries.sleep,
              label: _l10n.energyFocusSleepHours,
            ),
            const SizedBox(height: 8),
            _SleepBars(
              hours: [
                for (final day in widget.report.days)
                  widget.sleepHours[civilDayKey(day.day)],
              ],
              axisWidth: axisWidth,
              l10n: _l10n,
              selected: selected,
            ),
            const SizedBox(height: 12),
          ],
          if (showDoseDays) ...[
            SeriesLegend(
              series: EnergySeries.medication,
              label: _l10n.energyFocusDoseDays,
            ),
            const SizedBox(height: 6),
            Padding(
              padding: EdgeInsets.only(left: axisWidth),
              child: SizedBox(
                height: 12,
                child: CustomPaint(
                  painter: _DoseDaysPainter(
                    taken: [
                      for (final day in widget.report.days)
                        widget.doseDays.contains(civilDayKey(day.day)),
                    ],
                    color: EnergyPalette.of(context).medication,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Dias seguidos com check-in formam um trecho; o dia vazio corta a linha.
  List<List<FlSpot>> _dayRuns(EnergySeries series) {
    final runs = <List<FlSpot>>[[]];
    for (final (index, day) in widget.report.days.indexed) {
      final stats = series == EnergySeries.energy
          ? day.group.energy
          : day.group.focus;
      if (stats == null) {
        if (runs.last.isNotEmpty) runs.add([]);
        continue;
      }
      runs.last.add(
        FlSpot(
          index.toDouble(),
          stats.mean,
          // A média de valores iguais pode passar deles por arredondamento.
          yError: FlErrorRange(
            lowerBy: math.max(0, stats.mean - stats.min),
            upperBy: math.max(0, stats.max - stats.mean),
          ),
        ),
      );
    }
    return runs;
  }

  _Axis _dayAxis() {
    final curve = buildDayEnergyCurve(
      day: _period.start,
      checkIns: widget.report.all.entries,
    );
    final now = _period.start == widget.today
        ? hourOfDay(DateTime.now(), widget.today)
        : null;
    return _Axis(0, dayAxisEnd(curve, nowHour: now), hourAxisLabel);
  }

  _Axis _rangeAxis(BuildContext context, double plotWidth) {
    final days = widget.report.days;
    final locale = _l10n.localeName;
    final fontSize = axisTextStyle(context).fontSize!;
    final weekly = _period.kind == EnergyPeriodKind.week;
    final monthly = _period.kind == EnergyPeriodKind.month;
    final format = weekly
        // Sem espaço para "seg.", só a inicial; a data sai no toque.
        ? DateFormat(
            plotWidth / days.length >= fontSize * 3.2 ? 'EEE' : 'EEEEE',
            locale,
          )
        : monthly
        ? DateFormat('d', locale)
        : DateFormat.Md(locale);
    final fits = math.max(1, (plotWidth / (fontSize * 4.2)).floor());
    final every = weekly
        ? 1
        : monthly
        ? 7
        : math.max(1, (days.length / fits).ceil());
    return _Axis(
      -0.5,
      days.length - 0.5,
      (index) => index < 0 || index >= days.length || index % every != 0
          ? null
          : format.format(days[index].day),
    );
  }
}

class _Axis {
  const _Axis(this.minX, this.maxX, this.label);

  final double minX;
  final double maxX;
  final String? Function(int x) label;
}

class _ReadoutView extends StatelessWidget {
  const _ReadoutView({
    required this.readout,
    required this.actionLabel,
    required this.onAction,
  });

  final _Readout readout;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(readout.title, style: theme.textTheme.titleSmall),
        for (final (series, text) in readout.rows)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  child: series == null ? null : SeriesKey(series),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    text,
                    style: theme.textTheme.bodyMedium?.copyWith(color: ink),
                  ),
                ),
              ],
            ),
          ),
        if (onAction != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: ink),
              onPressed: onAction,
              child: Text(actionLabel),
            ),
          ),
      ],
    );
  }
}

/// Horas dormidas por dia, no mesmo eixo de dias dos painéis de cima.
class _SleepBars extends StatelessWidget {
  const _SleepBars({
    required this.hours,
    required this.axisWidth,
    required this.l10n,
    required this.selected,
  });

  /// `null` = noite sem leitura.
  final List<double?> hours;
  final double axisWidth;
  final AppLocalizations l10n;
  final int? selected;

  @override
  Widget build(BuildContext context) {
    final palette = EnergyPalette.of(context);
    final top = hours.fold(8.0, (max, h) => math.max(max, h ?? 0));
    return SizedBox(
      height: 84,
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, box) {
            final slot = (box.maxWidth - axisWidth) / hours.length;
            return BarChart(
              duration: Duration.zero,
              BarChartData(
                minY: 0,
                maxY: top,
                alignment: BarChartAlignment.spaceAround,
                barTouchData: const BarTouchData(enabled: false),
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: 4,
                  getDrawingHorizontalLine: (_) =>
                      FlLine(color: palette.grid, strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  bottomTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 4,
                      reservedSize: axisWidth,
                      getTitlesWidget: (value, meta) => value % 4 != 0
                          ? const SizedBox.shrink()
                          : SideTitleWidget(
                              meta: meta,
                              space: 6,
                              child: AxisLabel(
                                l10n.energyFocusHours('${value.toInt()}'),
                                align: TextAlign.end,
                              ),
                            ),
                    ),
                  ),
                ),
                barGroups: [
                  for (final (index, value) in hours.indexed)
                    BarChartGroupData(
                      x: index,
                      barRods: [
                        BarChartRodData(
                          toY: value ?? 0,
                          width: (slot * 0.6).clamp(1.5, 20),
                          color: selected == null || selected == index
                              ? palette.sleep
                              : palette.sleep.withValues(alpha: 0.5),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DoseDaysPainter extends CustomPainter {
  const _DoseDaysPainter({required this.taken, required this.color});

  final List<bool> taken;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / taken.length;
    final radius = math.min(4.0, slot * 0.35);
    final paint = Paint()..color = color;
    for (final (index, value) in taken.indexed) {
      if (!value) continue;
      canvas.drawCircle(
        Offset((index + 0.5) * slot, size.height / 2),
        radius,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DoseDaysPainter old) =>
      old.color != color || old.taken != taken;
}
