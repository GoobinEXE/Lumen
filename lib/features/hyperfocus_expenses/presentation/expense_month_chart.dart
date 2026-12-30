import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/responsive.dart';
import '../domain/expense_month.dart';
import 'expense_format.dart';

/// Barras do mês em trechos de 7 dias (1–7, 8–14…). Trecho sem gasto fica sem
/// barra; o toque mostra o valor.
class ExpenseMonthChart extends StatelessWidget {
  const ExpenseMonthChart({super.key, required this.view, required this.l10n});

  final ExpenseMonthView view;
  final AppLocalizations l10n;

  /// Teto redondo (1, 2 ou 5 × 10ⁿ) acima do maior trecho.
  static double niceCeiling(double value) {
    if (value <= 0) return 1;
    final unit = math.pow(10, (math.log(value) / math.ln10).floor()).toDouble();
    for (final step in const [1, 2, 5]) {
      if (value <= unit * step * 1.000001) return unit * step;
    }
    return unit * 10;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final accent = isDark ? AppColors.primaryLight : AppColors.success;
    final money = expenseCurrency(l10n.localeName);
    final compact = NumberFormat.compactSimpleCurrency(locale: l10n.localeName);
    final weeks = view.weeks;
    final maxY = niceCeiling(
      weeks.fold(0, (top, w) => w.total > top ? w.total : top),
    );
    // O eixo cresce pouco com o texto: os valores completos estão na lista.
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.25);
    final axisStyle = TextStyle(fontSize: 11, color: muted);
    // Tela estreita com texto grande: só o primeiro dia de cada trecho cabe.
    final startOnly = isNarrow(context) && scaler.scale(1) > 1.1;
    String rangeOf(ExpenseWeek w) => startOnly || w.firstDay == w.lastDay
        ? '${w.firstDay}'
        : '${w.firstDay}–${w.lastDay}';
    String describe(ExpenseWeek w) =>
        l10n.expenseChartRange(w.firstDay, w.lastDay, money.format(w.total));

    return Semantics(
      label: [
        l10n.expenseChartTitle,
        for (final w in weeks) describe(w),
      ].join('. '),
      excludeSemantics: true,
      child: RepaintBoundary(
        child: SizedBox(
          height: 168,
          child: BarChart(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 200),
            BarChartData(
              minY: 0,
              maxY: maxY,
              alignment: BarChartAlignment.spaceAround,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: maxY / 2,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: muted.withValues(alpha: 0.2), strokeWidth: 1),
              ),
              barTouchData: BarTouchData(
                // A área de toque passa da barra fina.
                touchExtraThreshold: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
                touchTooltipData: BarTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  maxContentWidth: 180,
                  getTooltipColor: (_) =>
                      isDark ? AppColors.textLight : AppColors.textDark,
                  getTooltipItem: (group, _, _, _) => BarTooltipItem(
                    describe(weeks[group.x]),
                    TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.textDark : AppColors.textLight,
                    ),
                  ),
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: maxY / 2,
                    reservedSize: scaler.scale(58),
                    getTitlesWidget: (value, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text(
                        compact.format(value),
                        textScaler: scaler,
                        maxLines: 1,
                        style: axisStyle,
                      ),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: scaler.scale(24),
                    getTitlesWidget: (value, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text(
                        rangeOf(weeks[value.toInt()]),
                        textScaler: scaler,
                        style: axisStyle,
                      ),
                    ),
                  ),
                ),
              ),
              barGroups: [
                for (final (i, w) in weeks.indexed)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: w.total,
                        width: 20,
                        color: accent,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
