import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/providers.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../data/task_completion_log.dart';
import '../domain/task_completion.dart';
import 'task_providers.dart';

/// Tarefas feitas por dia nos últimos 7 dias. Recarrega junto com a lista.
final weeklyTaskCompletionsProvider = Provider<List<int>>((ref) {
  ref.watch(tasksListProvider);
  final log = TaskCompletionLog(ref.watch(sharedPreferencesProvider));
  return completionsPerDay(log.readSync(), ref.watch(lumenTodayProvider));
});

/// Barras da semana na Central de Tarefas (TSK06). Sem meta e sem cobrança.
class TaskWeekChart extends ConsumerWidget {
  const TaskWeekChart({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = ref.watch(appLocalizationsProvider);
    final counts = ref.watch(weeklyTaskCompletionsProvider);
    final total = counts.fold<int>(0, (a, b) => a + b);
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;
    final muted = AppColors.mutedText(isDark);
    final today = ref.watch(lumenTodayProvider);
    final maxY = counts.fold<int>(0, (a, b) => b > a ? b : a);

    return GlassSurface(
      padding: const EdgeInsets.all(AppSpacing.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.taskWeekTitle,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            total == 0 ? l10n.taskWeekEmpty : l10n.taskWeekTotal(total),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Semantics(
            label: l10n.taskWeekTotal(total),
            excludeSemantics: true,
            child: SizedBox(
              height: 120,
              child: BarChart(
                BarChartData(
                  maxY: (maxY < 3 ? 3 : maxY).toDouble(),
                  barTouchData: BarTouchData(enabled: false),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    leftTitles: const AxisTitles(),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 22,
                        getTitlesWidget: (value, meta) {
                          final day = today.subtract(
                            Duration(days: counts.length - 1 - value.toInt()),
                          );
                          return SideTitleWidget(
                            meta: meta,
                            child: Text(
                              DateFormat.E(l10n.localeName).format(day),
                              style: TextStyle(fontSize: 11, color: muted),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < counts.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: counts[i].toDouble(),
                            width: 16,
                            color: i == counts.length - 1
                                ? accent
                                : accent.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
