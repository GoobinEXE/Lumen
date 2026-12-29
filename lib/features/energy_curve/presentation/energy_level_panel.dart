import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/energy_curve.dart';
import '../domain/energy_filter.dart';
import 'energy_style.dart';

/// Uma série de níveis, cortada em trechos: a lacuna separa um do outro.
class LevelLine {
  const LevelLine(this.series, this.runs);

  final EnergySeries series;
  final List<List<FlSpot>> runs;
}

List<FlSpot> spotsOf(List<EnergyPoint> points) => [
  for (final point in points) FlSpot(point.hour, point.level),
];

/// Fim do eixo do dia: 24 h, ou mais quando há registro (ou agora) depois da
/// meia-noite, antes de dormir.
double dayAxisEnd(DayEnergyCurve curve, {double? nowHour}) {
  final last = [
    ?nowHour,
    for (final point in curve.energy) point.hour,
  ].fold(24.0, math.max);
  return last.ceilToDouble();
}

String? hourAxisLabel(int hour) => hour % 6 == 0 ? '${hour % 24}h' : null;

/// Texto do eixo. Cresce com o ajuste da pessoa até 1,3: acima disso o
/// gráfico não caberia, e o valor completo sai no texto abaixo dele.
TextStyle axisTextStyle(BuildContext context) => TextStyle(
  fontSize: MediaQuery.textScalerOf(
    context,
  ).clamp(maxScaleFactor: 1.3).scale(11),
  height: 1.15,
  color: AppColors.mutedText(Theme.of(context).brightness == Brightness.dark),
);

/// Largura da coluna de palavras, até 36% de [maxWidth]. O que não couber
/// quebra em duas linhas.
double axisWidthFor(
  BuildContext context,
  Iterable<String> words,
  double maxWidth,
) {
  final style = DefaultTextStyle.of(
    context,
  ).style.merge(axisTextStyle(context));
  var widest = 0.0;
  for (final word in words) {
    final painter = TextPainter(
      text: TextSpan(text: word, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    widest = math.max(widest, painter.width);
    painter.dispose();
  }
  return math.min(widest.ceilToDouble() + 8, maxWidth * 0.36);
}

/// Rótulo de eixo: não herda de novo o aumento de texto já aplicado.
class AxisLabel extends StatelessWidget {
  const AxisLabel(this.text, {super.key, this.align = TextAlign.center});

  final String text;
  final TextAlign align;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: align,
    textScaler: TextScaler.noScaling,
    style: axisTextStyle(context),
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
  );
}

/// Painel de níveis de 1 a 5. Com [words] mostra a palavra de cada nível; o
/// toque é de quem usa o painel.
class LevelPanel extends StatelessWidget {
  const LevelPanel({
    super.key,
    required this.height,
    required this.minX,
    required this.maxX,
    required this.lines,
    required this.bottomLabel,
    this.words = const {},
    this.axisWidth = 0,
    this.sleepBands = const [],
    this.medicationBands = const [],
    this.nowX,
    this.selectedX,
    this.markerRadius = 4,
  });

  final double height;
  final double minX;
  final double maxX;
  final List<LevelLine> lines;

  /// Texto do eixo x para um valor inteiro, ou `null` para não escrever.
  final String? Function(int x) bottomLabel;
  final Map<int, String> words;
  final double axisWidth;
  final List<HourBand> sleepBands;
  final List<HourBand> medicationBands;
  final double? nowX;
  final double? selectedX;
  final double markerRadius;

  @override
  Widget build(BuildContext context) {
    final palette = EnergyPalette.of(context);
    final muted = AppColors.mutedText(palette.isDark);
    final bottomHeight = (axisTextStyle(context).fontSize! * 1.3) + 8;

    LineChartBarData bar(EnergySeries series, List<FlSpot> spots) {
      final color = palette.of(series);
      final square = series == EnergySeries.focus;
      return LineChartBarData(
        spots: spots,
        color: color,
        barWidth: 2,
        isStrokeCapRound: true,
        isStrokeJoinRound: true,
        dashArray: square ? const [5, 5] : null,
        errorIndicatorData: FlErrorIndicatorData(
          painter: (_) => FlSimpleErrorPainter(
            lineColor: color.withValues(alpha: 0.45),
            lineWidth: 2,
            capLength: 0,
          ),
        ),
        dotData: FlDotData(
          getDotPainter: (spot, _, _, _) {
            final radius = spot.x == selectedX
                ? markerRadius + 2
                : markerRadius;
            return square
                ? FlDotSquarePainter(
                    size: radius * 2,
                    color: color,
                    strokeWidth: 1.5,
                    strokeColor: palette.surface,
                  )
                : FlDotCirclePainter(
                    radius: radius,
                    color: color,
                    strokeWidth: 1.5,
                    strokeColor: palette.surface,
                  );
          },
        ),
      );
    }

    return SizedBox(
      height: height,
      child: RepaintBoundary(
        child: LineChart(
          // O gráfico troca de período, não se transforma em outro.
          duration: Duration.zero,
          LineChartData(
            minX: minX,
            maxX: maxX,
            minY: 0.5,
            maxY: 5.5,
            lineTouchData: const LineTouchData(enabled: false),
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              show: words.isNotEmpty,
              drawVerticalLine: false,
              horizontalInterval: 1,
              checkToShowHorizontalLine: (value) =>
                  words.containsKey(value.round()),
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: palette.grid, strokeWidth: 1),
            ),
            rangeAnnotations: RangeAnnotations(
              verticalRangeAnnotations: [
                for (final (bands, color) in [
                  (sleepBands, palette.sleepBand),
                  (medicationBands, palette.medicationBand),
                ])
                  for (final band in bands)
                    if (band.startHour < maxX)
                      VerticalRangeAnnotation(
                        x1: band.startHour,
                        x2: math.min(band.endHour, maxX),
                        color: color,
                      ),
              ],
            ),
            extraLinesData: ExtraLinesData(
              verticalLines: [
                if (nowX case final now?)
                  VerticalLine(
                    x: now,
                    color: muted.withValues(alpha: 0.7),
                    strokeWidth: 1,
                    dashArray: const [3, 3],
                  ),
                if (selectedX case final selected?)
                  VerticalLine(x: selected, color: muted, strokeWidth: 1),
              ],
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: words.isNotEmpty,
                  interval: 1,
                  reservedSize: axisWidth,
                  getTitlesWidget: (value, meta) {
                    final word = value == value.roundToDouble()
                        ? words[value.toInt()]
                        : null;
                    if (word == null) return const SizedBox.shrink();
                    return SideTitleWidget(
                      meta: meta,
                      space: 6,
                      child: SizedBox(
                        width: axisWidth - 6,
                        child: AxisLabel(word, align: TextAlign.end),
                      ),
                    );
                  },
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 1,
                  reservedSize: bottomHeight,
                  getTitlesWidget: (value, meta) {
                    final label = value == value.roundToDouble()
                        ? bottomLabel(value.toInt())
                        : null;
                    if (label == null) return const SizedBox.shrink();
                    return SideTitleWidget(
                      meta: meta,
                      space: 6,
                      child: AxisLabel(label),
                    );
                  },
                ),
              ),
            ),
            lineBarsData: [
              for (final line in lines)
                for (final run in line.runs)
                  if (run.isNotEmpty) bar(line.series, run),
            ],
          ),
        ),
      ),
    );
  }
}
