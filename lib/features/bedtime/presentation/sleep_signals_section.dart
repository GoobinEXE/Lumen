import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/widgets/glass_toast.dart';
import '../../../integrations/sleep_signals/sleep_signals_platform.dart';
import '../../../integrations/system/system_settings.dart';
import '../../profile/data/user_profile_repository.dart';
import '../../profile/domain/daily_rhythm.dart';
import '../data/sleep_signals_sync.dart';

/// Card de Ajustes com as ferramentas de sono do aparelho. Cada aparelho vê
/// só o que tem: no iPhone, onde ligar o Filtro de Foco e os atalhos do
/// Relaxar; no Android, a detecção de sono e o modo Hora de dormir.
class SleepSignalsSection extends ConsumerWidget {
  const SleepSignalsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status =
        ref.watch(sleepSignalsStatusProvider).valueOrNull ??
        SleepSignalsStatus.none;
    if (status.platform == SleepSignalsPlatformKind.none) {
      return const SizedBox.shrink();
    }
    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final muted = AppColors.mutedText(theme.brightness == Brightness.dark);

    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(AppIcons.sleep, color: AppColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.sleepSignalsTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            l10n.sleepSignalsSubtitle,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 12),
          if (status.platform == SleepSignalsPlatformKind.ios)
            ..._iosSteps(l10n, theme, muted)
          else
            ..._androidControls(context, ref, l10n, theme, muted, status),
        ],
      ),
    );
  }

  List<Widget> _iosSteps(AppLocalizations l10n, ThemeData theme, Color muted) {
    Widget step(String title, String body) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.labelLarge),
          const SizedBox(height: 2),
          Text(body, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
        ],
      ),
    );
    return [
      Text(
        l10n.sleepSignalsInBed,
        style: theme.textTheme.bodySmall?.copyWith(color: muted),
      ),
      step(l10n.sleepSignalsFocusTitle, l10n.sleepSignalsFocusSteps),
      step(l10n.sleepSignalsShortcutsTitle, l10n.sleepSignalsShortcutsSteps),
    ];
  }

  List<Widget> _androidControls(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    ThemeData theme,
    Color muted,
    SleepSignalsStatus status,
  ) {
    final platform = ref.read(sleepSignalsPlatformProvider);
    final rhythm = ref.watch(userProfileProvider.select((p) => p.rhythm));
    final hasTimes =
        DailyRhythm.isValidTime(rhythm.sleepTime) &&
        DailyRhythm.isValidTime(rhythm.wakeTime);

    Future<void> toggleDetection(bool value) async {
      HapticFeedback.selectionClick();
      final ok = await platform.setSleepDetection(value);
      ref.invalidate(sleepSignalsStatusProvider);
      if (value && !ok && context.mounted) {
        showGlassToast(context, l10n.sleepDetectionDenied);
      }
    }

    Future<void> toggleMode(bool value) async {
      HapticFeedback.selectionClick();
      final result = await platform.configureBedtimeMode(
        enabled: value,
        sleepTime: rhythm.sleepTime,
        wakeTime: rhythm.wakeTime,
        name: l10n.bedtimeModeName,
      );
      ref.invalidate(sleepSignalsStatusProvider);
      if (!context.mounted) return;
      switch (result) {
        case BedtimeModeResult.enabled:
          final hm = DateFormat.Hm(l10n.localeName);
          String format(String hhmm) {
            final t = DailyRhythm.parseTime(hhmm)!;
            return hm.format(DateTime(2000, 1, 1, t.$1, t.$2));
          }
          showGlassToast(
            context,
            l10n.bedtimeModeOn(
              format(rhythm.sleepTime!),
              format(rhythm.wakeTime!),
            ),
          );
        case BedtimeModeResult.needsAccess:
          showGlassToast(context, l10n.bedtimeModeNeedsAccess);
        case BedtimeModeResult.needsTimes:
          showGlassToast(context, l10n.bedtimeModeNeedsTimes);
        case BedtimeModeResult.failed:
          showGlassToast(context, l10n.bedtimeModeFailed);
        case BedtimeModeResult.disabled:
          break;
      }
    }

    return [
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.sleepDetectionTitle),
        subtitle: Text(
          status.sleepDetectionAvailable
              ? l10n.sleepDetectionSubtitle
              : l10n.sleepDetectionUnavailable,
        ),
        value: status.sleepDetectionEnabled && status.sleepDetectionPermission,
        onChanged: status.sleepDetectionAvailable ? toggleDetection : null,
      ),
      if (status.sleepDetectionEnabled && !status.sleepDetectionPermission)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => SystemSettings().open(SystemSettingsTarget.app),
            child: Text(l10n.sleepDetectionDenied),
          ),
        ),
      if (status.bedtimeModeSupported) ...[
        const SizedBox(height: 8),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.bedtimeModeTitle),
          subtitle: Text(l10n.bedtimeModeSubtitle),
          value: status.bedtimeModeEnabled,
          onChanged: hasTimes && status.bedtimeModeAccess ? toggleMode : null,
        ),
        if (!hasTimes)
          Text(
            l10n.bedtimeModeNeedsTimes,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          )
        else if (!status.bedtimeModeAccess) ...[
          Text(
            l10n.bedtimeModeNeedsAccess,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: platform.openBedtimeModeAccess,
              child: Text(l10n.bedtimeModeOpenAccess),
            ),
          ),
        ],
      ],
    ];
  }
}
