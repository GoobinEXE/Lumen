import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/lumen_shell.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../medications/presentation/providers/medication_providers.dart';
import '../../sleep_analytics/presentation/sleep_dashboard_card.dart';
import '../domain/energy_curve.dart';
import '../domain/energy_filter.dart';
import 'energy_level_panel.dart';
import 'energy_providers.dart';
import 'energy_style.dart';

/// Curva de hoje: check-ins de energia e foco, janela do remédio e sono.
final todayEnergyCurveProvider = Provider<DayEnergyCurve>((ref) {
  final sleep = ref.watch(sleepHistoryProvider).valueOrNull ?? const [];
  return buildDayEnergyCurve(
    day: ref.watch(lumenTodayProvider),
    checkIns: ref.watch(moodEntriesProvider).valueOrNull ?? const [],
    sleep: [for (final night in sleep) (night.bedtime, night.wakeTime)],
    doseWindows: doseWindowsOf(
      ref.watch(todayMedicationLogsProvider).valueOrNull ?? const [],
      ref.watch(medicationsListProvider).valueOrNull ?? const [],
    ),
  );
});

/// Card do Início com a curva de energia e foco do dia (VIS01). O toque abre
/// Energia e foco.
class EnergyCurveCard extends ConsumerWidget {
  const EnergyCurveCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final palette = EnergyPalette.of(context);
    final l10n = ref.watch(appLocalizationsProvider);
    final curve = ref.watch(todayEnergyCurveProvider);
    final nowHour = hourOfDay(DateTime.now(), ref.watch(lumenTodayProvider));

    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.card,
        AppSpacing.card,
        AppSpacing.card,
        4,
      ),
      onTap: () => openEnergyFocusScreen(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HealthCardHeader(
            icon: Icons.show_chart_rounded,
            accent: palette.energy,
            title: l10n.energyCurveTitle,
            subtitle: l10n.energyCurveSubtitle,
          ),
          const SizedBox(height: 16),
          if (!curve.hasCheckIns)
            Text(l10n.energyCurveEmpty, style: theme.textTheme.bodyMedium)
          else ...[
            Semantics(
              label: l10n.energyCurveSemantics(curve.energy.length),
              excludeSemantics: true,
              child: LevelPanel(
                height: 160,
                minX: 0,
                maxX: dayAxisEnd(curve, nowHour: nowHour),
                lines: [
                  LevelLine(EnergySeries.energy, [spotsOf(curve.energy)]),
                  LevelLine(EnergySeries.focus, [spotsOf(curve.focus)]),
                ],
                sleepBands: curve.sleepBands,
                medicationBands: curve.medicationBands,
                nowX: nowHour,
                bottomLabel: hourAxisLabel,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                for (final (series, label) in [
                  (EnergySeries.energy, l10n.energyCurveLegendEnergy),
                  (EnergySeries.focus, l10n.energyCurveLegendFocus),
                  if (curve.medicationBands.isNotEmpty)
                    (EnergySeries.medication, l10n.energyCurveLegendMedication),
                  if (curve.sleepBands.isNotEmpty)
                    (EnergySeries.sleep, l10n.energyCurveLegendSleep),
                ])
                  SeriesLegend(series: series, label: label),
              ],
            ),
          ],
          Semantics(
            button: true,
            hint: l10n.navOpensScreenHint(l10n.energyFocusTitle),
            onTap: () => openEnergyFocusScreen(context),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: kMinTapTarget),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.energyFocusOpen,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  Icon(
                    AppIcons.chevron,
                    size: 20,
                    color: AppColors.mutedText(palette.isDark),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
