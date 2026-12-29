import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../../core/theme/app_colors.dart';
import 'detail_parts.dart';

const double _plotHeight = 160;

Color _gridColor(bool isDark) => isDark
    ? AppColors.surfaceContainerHighestDark
    : AppColors.surfaceContainerHighLight;

Color _surface(bool isDark) =>
    isDark ? AppColors.cardDark : AppColors.cardLight;

FlTitlesData _titles(BuildContext context, double interval) => FlTitlesData(
  topTitles: const AxisTitles(),
  rightTitles: const AxisTitles(),
  bottomTitles: const AxisTitles(),
  leftTitles: AxisTitles(
    sideTitles: SideTitles(
      showTitles: true,
      interval: interval,
      reservedSize: detailAxisWidth(context),
      getTitlesWidget: (value, meta) => SideTitleWidget(
        meta: meta,
        space: 6,
        child: Text('${value.round()}', style: detailAxisStyle(context)),
      ),
    ),
  ),
);

FlGridData _grid(bool isDark, double interval) => FlGridData(
  drawVerticalLine: false,
  horizontalInterval: interval,
  getDrawingHorizontalLine: (_) =>
      FlLine(color: _gridColor(isDark), strokeWidth: 1),
);

/// Passo inteiro que dá no máximo quatro divisões.
double _niceStep(double range) {
  for (final step in const [1, 2, 5, 10, 20, 25, 50, 100]) {
    if (range / step <= 4) return step.toDouble();
  }
  return (range / 4).ceilToDouble();
}

/// Barra por dia, empilhada quando há mais de um valor. Dia sem leitura
/// (`null`) não tem barra.
class DayBars extends StatelessWidget {
  const DayBars({
    super.key,
    required this.l10n,
    required this.title,
    required this.days,
    required this.values,
    required this.colors,
    required this.describe,
    this.threshold,
  });

  final AppLocalizations l10n;
  final String title;
  final List<DateTime> days;

  /// De baixo para cima, na ordem de [colors].
  final List<List<double>?> values;
  final List<Color> colors;
  final String Function(DateTime day) describe;
  final double? threshold;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    var top = threshold ?? 1;
    for (final v in values) {
      top = math.max(top, (v ?? const []).fold(0, (a, b) => a + b));
    }
    final step = _niceStep(top);
    final maxY = (top / step).ceil() * step;

    return DayChartFrame(
      l10n: l10n,
      semanticTitle: title,
      days: days,
      leftAxisWidth: detailAxisWidth(context),
      describe: describe,
      builder: (context, selected) => LayoutBuilder(
        builder: (context, constraints) {
          final slot =
              (constraints.maxWidth - detailAxisWidth(context)) / days.length;
          final width = math.min(24.0, math.max(3.0, slot * 0.68));
          return SizedBox(
            height: _plotHeight,
            child: BarChart(
              duration: Duration.zero,
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                minY: 0,
                maxY: maxY,
                barTouchData: const BarTouchData(enabled: false),
                borderData: FlBorderData(show: false),
                gridData: _grid(isDark, step),
                titlesData: _titles(context, step),
                extraLinesData: ExtraLinesData(
                  horizontalLines: [
                    if (threshold != null)
                      HorizontalLine(
                        y: threshold!,
                        color: Theme.of(context).colorScheme.onSurface,
                        strokeWidth: 1.5,
                        dashArray: const [4, 3],
                      ),
                  ],
                ),
                barGroups: [
                  for (final (i, value) in values.indexed)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        _rod(value, width, isDark, dim: _dim(selected, i)),
                      ],
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  static bool _dim(int? selected, int i) => selected != null && selected != i;

  BarChartRodData _rod(
    List<double>? value,
    double width,
    bool isDark, {
    required bool dim,
  }) {
    final parts = value ?? const <double>[];
    var from = 0.0;
    final items = <BarChartRodStackItem>[];
    for (final (i, part) in parts.indexed) {
      if (part <= 0) continue;
      items.add(
        BarChartRodStackItem(
          from,
          from + part,
          colors[i].withValues(alpha: dim ? 0.4 : 1),
          // Folga na cor do fundo entre um estágio e o outro.
          borderSide: BorderSide(
            color: _surface(isDark),
            width: parts.length > 1 ? 1 : 0,
          ),
        ),
      );
      from += part;
    }
    return BarChartRodData(
      toY: from,
      width: width,
      color: Colors.transparent,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
      rodStackItems: items,
    );
  }
}

/// Linha por dia. Entre dois dias sem leitura a linha para: nada é ligado
/// por cima da lacuna.
class DayLine extends StatelessWidget {
  const DayLine({
    super.key,
    required this.l10n,
    required this.title,
    required this.days,
    required this.values,
    required this.describe,
  });

  final AppLocalizations l10n;
  final String title;
  final List<DateTime> days;
  final List<double?> values;
  final String Function(DateTime day) describe;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final read = values.whereType<double>().toList();
    final low = read.reduce(math.min);
    final high = read.reduce(math.max);
    final step = _niceStep(math.max(high - low, 4));
    final minY = math.max(0.0, (low / step).floor() * step);
    var maxY = (high / step).ceil() * step;
    if (maxY <= minY) maxY = minY + step;
    final color = detailAccent(isDark);
    // Um ponto por dia em 30 dias vira ruído; os isolados sempre aparecem.
    final sparse = days.length > 16;
    bool isolated(int i) =>
        (i == 0 || values[i - 1] == null) &&
        (i == values.length - 1 || values[i + 1] == null);

    return DayChartFrame(
      l10n: l10n,
      semanticTitle: title,
      days: days,
      leftAxisWidth: detailAxisWidth(context),
      describe: describe,
      builder: (context, selected) => SizedBox(
        height: _plotHeight,
        child: LineChart(
          duration: Duration.zero,
          LineChartData(
            minX: -0.5,
            maxX: days.length - 0.5,
            minY: minY,
            maxY: maxY,
            lineTouchData: const LineTouchData(enabled: false),
            borderData: FlBorderData(show: false),
            gridData: _grid(isDark, step),
            titlesData: _titles(context, step),
            extraLinesData: ExtraLinesData(
              verticalLines: [
                if (selected != null)
                  VerticalLine(
                    x: selected.toDouble(),
                    color: AppColors.mutedText(isDark),
                    strokeWidth: 1,
                  ),
              ],
            ),
            lineBarsData: [
              LineChartBarData(
                color: color,
                barWidth: 2,
                spots: [
                  for (final (i, v) in values.indexed)
                    v == null ? FlSpot.nullSpot : FlSpot(i.toDouble(), v),
                ],
                dotData: FlDotData(
                  checkToShowDot: (spot, _) =>
                      spot.x == selected || !sparse || isolated(spot.x.round()),
                  getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                    radius: 4,
                    color: color,
                    strokeWidth: 2,
                    strokeColor: _surface(isDark),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Célula da grade; `null` é dia sem nada para mostrar.
typedef GridCell = ({Color color, DetailMark mark, int count});

/// Grade de dias (colunas) por linha com rótulo: parte do dia ou horário.
class DayGrid extends StatelessWidget {
  const DayGrid({
    super.key,
    required this.l10n,
    required this.title,
    required this.days,
    required this.rows,
    required this.describe,
  });

  final AppLocalizations l10n;
  final String title;
  final List<DateTime> days;
  final List<({String label, List<GridCell?> cells})> rows;
  final String Function(DateTime day) describe;

  @override
  Widget build(BuildContext context) {
    final style = detailAxisStyle(context);
    final fontSize = MediaQuery.textScalerOf(context).scale(style.fontSize!);
    // Mede o maior rótulo: os idiomas têm larguras bem diferentes.
    var labelWidth = 0.0;
    for (final row in rows) {
      final painter = TextPainter(
        text: TextSpan(text: row.label, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      labelWidth = math.max(labelWidth, painter.width);
      painter.dispose();
    }
    labelWidth = (labelWidth + 8).ceilToDouble();
    final rowHeight = math.max(24.0, fontSize * 1.6);

    return LayoutBuilder(
      builder: (context, constraints) {
        // Com letra grande o rótulo sobe para cima da linha, senão ele toma o
        // lugar dos dias.
        final stacked = labelWidth > constraints.maxWidth * 0.35;
        final axis = stacked ? 0.0 : labelWidth;
        final slot = (constraints.maxWidth - axis) / days.length;
        final showCount = slot >= fontSize * 1.6;

        Widget cells(List<GridCell?> row, int? selected) => SizedBox(
          height: rowHeight,
          child: Row(
            children: [
              for (final (i, cell) in row.indexed)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(1),
                    child: cell == null
                        ? null
                        : Opacity(
                            opacity: selected == null || selected == i
                                ? 1
                                : 0.4,
                            child: _Cell(
                              cell: cell,
                              showCount: showCount,
                              fontSize: style.fontSize!,
                            ),
                          ),
                  ),
                ),
            ],
          ),
        );

        return DayChartFrame(
          l10n: l10n,
          semanticTitle: title,
          days: days,
          leftAxisWidth: axis,
          describe: describe,
          builder: (context, selected) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final row in rows)
                if (stacked) ...[
                  Text(row.label, style: style),
                  cells(row.cells, selected),
                ] else
                  Row(
                    children: [
                      SizedBox(
                        width: labelWidth,
                        child: Text(row.label, maxLines: 1, style: style),
                      ),
                      Expanded(child: cells(row.cells, selected)),
                    ],
                  ),
            ],
          ),
        );
      },
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.cell,
    required this.showCount,
    required this.fontSize,
  });

  final GridCell cell;
  final bool showCount;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: DetailSwatch(color: cell.color, mark: cell.mark),
        ),
        if (showCount && cell.count > 1)
          Text(
            '${cell.count}',
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              color: isDark ? AppColors.textDark : Colors.white,
            ),
          ),
      ],
    );
  }
}
