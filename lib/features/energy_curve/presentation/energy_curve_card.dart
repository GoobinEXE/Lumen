import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/providers.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../medications/domain/medication_catalog.dart';
import '../../medications/presentation/providers/medication_providers.dart';
import '../../sleep_analytics/presentation/sleep_dashboard_card.dart';
import '../domain/energy_curve.dart';

/// Curva de hoje: check-ins de energia e foco, janela do remédio e sono.
final todayEnergyCurveProvider = Provider<DayEnergyCurve>((ref) {
  final now = ref.watch(lumenTodayProvider);
  final mood = ref.watch(moodEntriesProvider).valueOrNull ?? const [];
  final sleep = ref.watch(sleepHistoryProvider).valueOrNull ?? const [];
  final logs = ref.watch(todayMedicationLogsProvider).valueOrNull ?? const [];
  final meds = ref.watch(medicationsListProvider).valueOrNull ?? const [];
  // Só remédio do catálogo que age por dose tem janela; livre e contínuo não.
  final hoursById = {
    for (final m in meds)
      if (m.effectModel == EffectModel.doseWindow &&
          m.catalogEntry?.doseProfile?.duration != null)
        m.id: m.effectDurationHours,
  };
  return buildDayEnergyCurve(
    day: now,
    checkIns: mood,
    sleep: [for (final night in sleep) (night.bedtime, night.wakeTime)],
    doseWindows: [
      for (final log in logs)
        if (log.takenAt != null && (hoursById[log.medicationId] ?? 0) > 0)
          (
            log.takenAt!,
            log.takenAt!.add(Duration(hours: hoursById[log.medicationId]!)),
          ),
    ],
  );
});

/// Card do Início com a curva de energia e foco do dia (VIS01).
class EnergyCurveCard extends ConsumerWidget {
  const EnergyCurveCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = ref.watch(appLocalizationsProvider);
    final curve = ref.watch(todayEnergyCurveProvider);
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;
    final muted = AppColors.mutedText(isDark);
    final focusColor = isDark ? AppColors.accentSoft : AppColors.accent;
    final today = ref.watch(lumenTodayProvider);
    final nowHour = hourOfDay(DateTime.now(), today);
    // Depois da meia-noite, antes de dormir, o eixo passa de 24 h.
    final lastHour = [
      nowHour,
      for (final p in curve.energy) p.hour,
    ].reduce((a, b) => a > b ? a : b);
    final maxX = lastHour > 24 ? lastHour.ceilToDouble() : 24.0;

    LineChartBarData line(List<EnergyPoint> points, Color color, bool dashed) {
      return LineChartBarData(
        spots: [for (final p in points) FlSpot(p.hour, p.level)],
        isCurved: points.length > 2,
        preventCurveOverShooting: true,
        color: color,
        barWidth: 3,
        dashArray: dashed ? const [6, 4] : null,
        dotData: FlDotData(
          show: true,
          getDotPainter: (spot, _, _, _) =>
              FlDotCirclePainter(radius: 3.5, color: color, strokeWidth: 0),
        ),
      );
    }

    return GlassSurface(
      padding: const EdgeInsets.all(AppSpacing.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HealthCardHeader(
            icon: Icons.show_chart_rounded,
            accent: accent,
            title: l10n.energyCurveTitle,
            subtitle: l10n.energyCurveSubtitle,
          ),
          const SizedBox(height: 16),
          if (!curve.hasCheckIns)
            Text(l10n.energyCurveEmpty, style: theme.textTheme.bodyMedium)
          else
            Semantics(
              label: l10n.energyCurveSemantics(curve.energy.length),
              excludeSemantics: true,
              child: SizedBox(
                height: 160,
                child: LineChart(
                  LineChartData(
                    minX: 0,
                    maxX: maxX,
                    minY: 0.5,
                    maxY: 5.5,
                    lineTouchData: const LineTouchData(enabled: false),
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                    rangeAnnotations: RangeAnnotations(
                      verticalRangeAnnotations: [
                        for (final band in curve.sleepBands)
                          VerticalRangeAnnotation(
                            x1: band.startHour,
                            x2: band.endHour,
                            color: AppColors.sleepRem.withValues(
                              alpha: isDark ? 0.28 : 0.14,
                            ),
                          ),
                        for (final band in curve.medicationBands)
                          VerticalRangeAnnotation(
                            x1: band.startHour,
                            x2: band.endHour,
                            color: accent.withValues(
                              alpha: isDark ? 0.18 : 0.12,
                            ),
                          ),
                      ],
                    ),
                    extraLinesData: ExtraLinesData(
                      verticalLines: [
                        VerticalLine(
                          x: nowHour,
                          color: muted.withValues(alpha: 0.6),
                          strokeWidth: 1,
                          dashArray: const [3, 3],
                        ),
                      ],
                    ),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      leftTitles: const AxisTitles(),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          interval: 6,
                          reservedSize: 22,
                          getTitlesWidget: (value, meta) => SideTitleWidget(
                            meta: meta,
                            child: Text(
                              '${value.toInt() % 24}h',
                              style: TextStyle(fontSize: 11, color: muted),
                            ),
                          ),
                        ),
                      ),
                    ),
                    lineBarsData: [
                      line(curve.energy, accent, false),
                      line(curve.focus, focusColor, true),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              _Legend(color: accent, label: l10n.energyCurveLegendEnergy),
              _Legend(color: focusColor, label: l10n.energyCurveLegendFocus),
              _Legend(
                color: accent.withValues(alpha: 0.3),
                label: l10n.energyCurveLegendMedication,
                block: true,
              ),
              _Legend(
                color: AppColors.sleepRem.withValues(alpha: 0.35),
                label: l10n.energyCurveLegendSleep,
                block: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label, this.block = false});

  final Color color;
  final String label;
  final bool block;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: block ? 12 : 14,
          height: block ? 12 : 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
