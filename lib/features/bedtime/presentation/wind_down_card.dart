import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../app/lumen_shell.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/time/civil_day.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../medications/domain/medication_catalog.dart';
import '../../medications/presentation/providers/medication_providers.dart';
import '../../profile/data/user_profile_repository.dart';
import '../../routine_mood/presentation/day_closing_line.dart';
import '../data/bedtime_prefs.dart';
import '../domain/bedtime.dart';

/// Bloco "Preparar para dormir" do Dia: aparece do começo do preparo até o
/// dia do Lumen virar. Lista de um toque; remédio de dormir e fechamento do
/// dia leem a dose e o check-in de fechamento.
class WindDownCard extends ConsumerWidget {
  const WindDownCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(bedtimeSettingsProvider);
    final sleepTime = ref.watch(
      userProfileProvider.select((p) => p.rhythm.sleepTime),
    );
    final today = ref.watch(lumenTodayProvider);
    final now = DateTime.now();
    if (!settings.enabled ||
        !showWindDown(
          now: now,
          today: today,
          sleepTime: sleepTime,
          leadMinutes: settings.leadMinutes,
        )) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;
    final l10n = ref.watch(appLocalizationsProvider);
    final state = ref.watch(windDownProvider).forDay(today);
    final bedtime = plannedBedtime(today, sleepTime)!;
    final timeLabel = DateFormat.Hm(l10n.localeName).format(bedtime);
    final remaining = bedtime.difference(now).inMinutes;

    final meds = ref.watch(medicationsListProvider).valueOrNull ?? const [];
    final sleepMedIds = {
      for (final med in meds)
        if (med.active && med.effectiveCategory == MedicationCategory.sleep)
          med.id,
    };
    final logs = ref.watch(todayMedicationLogsProvider).valueOrNull ?? const [];
    final sleepMedTaken = logs.any(
      (log) => sleepMedIds.contains(log.medicationId) && log.isTaken,
    );
    final dayClosed = (ref.watch(moodEntriesProvider).value ?? const []).any(
      (e) => e.isDayClosing && isSameCivilDay(e.day, today),
    );

    final tiles = <_WindDownTileData>[
      for (final item in WindDownItem.values)
        _WindDownTileData(
          icon: _icon(item),
          label: _label(l10n, item),
          checked: state.checked.contains(item),
          onTap: () {
            HapticFeedback.selectionClick();
            ref.read(windDownProvider.notifier).toggle(item);
          },
        ),
      if (sleepMedIds.isNotEmpty)
        _WindDownTileData(
          icon: AppIcons.medication,
          label: l10n.windDownSleepMed,
          checked: sleepMedTaken,
          onTap: () => openMedicationsScreen(context),
        ),
      _WindDownTileData(
        icon: Icons.nights_stay_outlined,
        label: l10n.windDownCloseDay,
        checked: dayClosed,
        onTap: dayClosed ? null : () => openDayClosing(context, today),
      ),
    ];
    final done = tiles.where((t) => t.checked).length;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.section),
      child: GlassSurface(
        padding: const EdgeInsets.all(AppSpacing.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(AppIcons.sleep, size: 20, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.windDownTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              remaining > 0
                  ? l10n.windDownSubtitleBefore(
                      timeLabel,
                      remaining >= 60
                          ? l10n.windDownHoursMinutes(
                              remaining ~/ 60,
                              remaining % 60,
                            )
                          : l10n.durationMinutes(remaining),
                    )
                  : l10n.windDownSubtitleAt(timeLabel),
              style: theme.textTheme.bodySmall?.copyWith(
                color: muted,
                fontSize: kMinBodySecondary,
              ),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth < 300 ? 2 : 3;
                final width =
                    (constraints.maxWidth - 8 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final tile in tiles)
                      SizedBox(
                        width: width,
                        child: _WindDownTile(
                          data: tile,
                          accent: accent,
                          muted: muted,
                          isDark: isDark,
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            Text(
              l10n.windDownProgress(done, tiles.length),
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ],
        ),
      ),
    );
  }

  static IconData _icon(WindDownItem item) => switch (item) {
    WindDownItem.dimLights => Icons.light_mode_outlined,
    WindDownItem.screensAway => AppIcons.phone,
    WindDownItem.alarmSet => Icons.alarm_rounded,
  };

  static String _label(AppLocalizations l10n, WindDownItem item) =>
      switch (item) {
        WindDownItem.dimLights => l10n.windDownDimLights,
        WindDownItem.screensAway => l10n.windDownScreensAway,
        WindDownItem.alarmSet => l10n.windDownAlarmSet,
      };
}

class _WindDownTileData {
  const _WindDownTileData({
    required this.icon,
    required this.label,
    required this.checked,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool checked;
  final VoidCallback? onTap;
}

class _WindDownTile extends StatelessWidget {
  const _WindDownTile({
    required this.data,
    required this.accent,
    required this.muted,
    required this.isDark,
  });

  final _WindDownTileData data;
  final Color accent;
  final Color muted;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.input);
    return Semantics(
      button: data.onTap != null,
      checked: data.checked,
      label: data.label,
      excludeSemantics: true,
      child: Material(
        color: data.checked
            ? accent.withValues(alpha: isDark ? 0.22 : 0.14)
            : (isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.black.withValues(alpha: 0.035)),
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: data.onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    data.checked ? AppIcons.check : data.icon,
                    size: 24,
                    color: data.checked ? accent : muted,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    data.label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: kMinBodySecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
