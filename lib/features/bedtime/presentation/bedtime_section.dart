import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/notifications/reminder_level.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/widgets/glass_chip.dart';
import '../../../core/widgets/reminder_level_picker.dart';
import '../../medications/presentation/widgets/system_time_picker.dart';
import '../../profile/data/user_profile_repository.dart';
import '../../profile/domain/daily_rhythm.dart';
import '../data/bedtime_prefs.dart';
import '../domain/bedtime.dart';

/// Card de Ajustes do preparo para dormir: liga o aviso, mostra a hora de
/// dormir do Perfil (editável aqui, o mesmo campo) e quanto tempo antes o
/// preparo começa.
class BedtimeSection extends ConsumerWidget {
  const BedtimeSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(appLocalizationsProvider);
    final settings = ref.watch(bedtimeSettingsProvider);
    final notifier = ref.read(bedtimeSettingsProvider.notifier);
    final profile = ref.watch(userProfileProvider);
    final sleepTime = profile.rhythm.sleepTime;
    final parsed = DailyRhythm.parseTime(sleepTime);
    final theme = Theme.of(context);
    final muted = AppColors.mutedText(theme.brightness == Brightness.dark);

    void update(BedtimeSettings next) {
      HapticFeedback.selectionClick();
      notifier.update(next);
    }

    Future<void> pickSleepTime() async {
      final picked = await showSystemTimePicker(
        context: context,
        initialTime: parsed == null
            ? const TimeOfDay(hour: 23, minute: 0)
            : TimeOfDay(hour: parsed.$1, minute: parsed.$2),
      );
      if (picked == null) return;
      HapticFeedback.selectionClick();
      // Mesmo campo do Perfil (D7). O shell replaneja avisos e remédios.
      await ref
          .read(userProfileProvider.notifier)
          .updateProfile(
            profile.copyWith(
              rhythm: profile.rhythm.copyWith(
                sleepTime: DailyRhythm.formatTime(picked.hour, picked.minute),
              ),
            ),
          );
    }

    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(AppIcons.sleep, color: AppColors.primary),
            title: Text(
              l10n.bedtimeSectionTitle,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              l10n.bedtimeSectionSubtitle,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            value: settings.enabled,
            onChanged: (value) => update(settings.copyWith(enabled: value)),
          ),
          if (settings.enabled) ...[
            const SizedBox(height: 8),
            Text(l10n.bedtimeSleepTimeLabel, style: theme.textTheme.labelLarge),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: GlassChip(
                label: parsed == null
                    ? l10n.bedtimeSleepTimeChoose
                    : DateFormat.Hm(
                        l10n.localeName,
                      ).format(DateTime(2000, 1, 1, parsed.$1, parsed.$2)),
                selected: parsed != null,
                avatar: const Icon(Icons.schedule_rounded, size: 16),
                onTap: pickSleepTime,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.bedtimeSleepTimeHint,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            const SizedBox(height: 16),
            Text(l10n.bedtimeLeadLabel, style: theme.textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final minutes in BedtimeSettings.leadChoices)
                  GlassChip(
                    label: l10n.minutesBeforeOption(minutes),
                    selected: settings.leadMinutes == minutes,
                    onTap: () =>
                        update(settings.copyWith(leadMinutes: minutes)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            ReminderLevelPicker(
              l10n: l10n,
              value: settings.level,
              levels: const [
                ReminderLevel.notification,
                ReminderLevel.highlighted,
              ],
              onChanged: (level) => update(settings.copyWith(level: level)),
            ),
          ],
        ],
      ),
    );
  }
}
