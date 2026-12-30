import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../integrations/health/health_app_source.dart';
import '../../sleep_analytics/presentation/sleep_dashboard_card.dart';
import '../domain/mental_battery.dart';

final mentalBatteryProvider = Provider<MentalBatteryReading>((ref) {
  final sleep = ref.watch(lastNightSleepProvider).valueOrNull;
  final recovery = ref.watch(lastRecoveryProvider).valueOrNull;
  final source = ref.watch(healthSourceStatusProvider).valueOrNull?.active;
  return MentalBatteryReading(
    remMinutes: sleep != null && sleep.hasRemReading
        ? sleep.remSleep.inMinutes
        : null,
    hrvMs: recovery?.hrvMs,
    hrvIsRmssd: source != null && source != HealthAppSource.appleHealthKit,
  );
});

/// Bateria mental (J4): REM e HRV lado a lado, cada um com o próprio limiar.
/// Sem nota única: o cálculo que junta os dois está em Pesquisar mais.
class MentalBatteryCard extends ConsumerWidget {
  const MentalBatteryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = ref.watch(appLocalizationsProvider);
    final reading = ref.watch(mentalBatteryProvider);
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;

    return GlassSurface(
      padding: const EdgeInsets.all(AppSpacing.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HealthCardHeader(
            icon: Icons.battery_5_bar_rounded,
            accent: accent,
            title: l10n.batteryTitle,
            subtitle: l10n.batterySubtitle,
          ),
          const SizedBox(height: 16),
          if (reading.isEmpty)
            Text(l10n.batteryEmpty, style: theme.textTheme.bodyMedium)
          else ...[
            _SignalRow(
              label: l10n.batteryRemLabel,
              value: reading.remMinutes == null
                  ? null
                  : l10n.durationMinutes(reading.remMinutes!),
              fraction: reading.remMinutes == null
                  ? 0
                  : MentalBatteryReading.fraction(
                      reading.remMinutes!,
                      MentalBatteryReading.remThresholdMinutes,
                    ),
              signal: reading.rem,
              hint: switch (reading.rem) {
                BatterySignal.low => l10n.batteryRemLow,
                BatterySignal.ok => l10n.batteryRemOk,
                BatterySignal.missing => l10n.batteryMissing,
              },
            ),
            const SizedBox(height: 14),
            _SignalRow(
              label: reading.hrvIsRmssd
                  ? l10n.batteryHrvRmssdLabel
                  : l10n.batteryHrvSdnnLabel,
              value: reading.hrvMs == null
                  ? null
                  : l10n.unitMilliseconds(reading.hrvMs!.toStringAsFixed(0)),
              fraction: reading.hrvMs == null
                  ? 0
                  : MentalBatteryReading.fraction(
                      reading.hrvMs!,
                      MentalBatteryReading.hrvThresholdMs,
                    ),
              signal: reading.hrv,
              hint: switch (reading.hrv) {
                BatterySignal.low => l10n.batteryHrvLow,
                BatterySignal.ok => l10n.batteryHrvOk,
                BatterySignal.missing => l10n.batteryMissing,
              },
            ),
            const SizedBox(height: 12),
            Text(
              l10n.batteryNoScoreNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.mutedText(isDark),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SignalRow extends StatelessWidget {
  const _SignalRow({
    required this.label,
    required this.value,
    required this.fraction,
    required this.signal,
    required this.hint,
  });

  final String label;
  final String? value;
  final double fraction;
  final BatterySignal signal;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final color = switch (signal) {
      BatterySignal.low => AppColors.warning,
      BatterySignal.ok => isDark ? AppColors.primaryLight : AppColors.primary,
      BatterySignal.missing => AppColors.mutedText(isDark),
    };
    return Semantics(
      label: '$label: ${value ?? '—'}. $hint',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: theme.textTheme.labelLarge)),
              Text(
                value ?? '—',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 8,
              color: color,
              backgroundColor: color.withValues(alpha: 0.15),
            ),
          ),
          const SizedBox(height: 4),
          Text(hint, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
