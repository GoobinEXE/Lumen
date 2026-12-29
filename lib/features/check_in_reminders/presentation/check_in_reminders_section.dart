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
import '../data/check_in_reminder_prefs.dart';
import '../domain/check_in_reminder_settings.dart';

/// Card de Ajustes: liga os lembretes de check-in, escolhe o modo (ao longo
/// do dia ou uma vez por dia) e a hora do fechamento do dia. No modo ao
/// longo do dia, também os horários fixos e quantos sorteados entram.
class CheckInRemindersSection extends ConsumerWidget {
  const CheckInRemindersSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(appLocalizationsProvider);
    final settings = ref.watch(checkInReminderSettingsProvider);
    final notifier = ref.read(checkInReminderSettingsProvider.notifier);
    final theme = Theme.of(context);
    final muted = AppColors.mutedText(theme.brightness == Brightness.dark);

    void update(CheckInReminderSettings next) {
      HapticFeedback.selectionClick();
      notifier.update(next);
    }

    Future<void> addTime() async {
      final picked = await showSystemTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 15, minute: 0),
      );
      if (picked == null) return;
      final value = formatHhMm(picked.hour, picked.minute);
      if (settings.fixedTimes.contains(value)) return;
      update(
        settings.copyWith(fixedTimes: [...settings.fixedTimes, value]..sort()),
      );
    }

    String timeLabel(String hhmm) {
      final parsed = parseHhMm(hhmm)!;
      return DateFormat.Hm(
        l10n.localeName,
      ).format(DateTime(2000, 1, 1, parsed.$1, parsed.$2));
    }

    final rhythm = ref.watch(userProfileProvider.select((p) => p.rhythm));
    // Hora do fechamento de um dia qualquer, para a dica abaixo dos chips.
    final closingAt = dayClosingReminderAt(
      settings: settings,
      day: DateTime(2000, 1, 1),
      wakeTime: rhythm.wakeTime,
      sleepTime: rhythm.sleepTime,
    );
    final closingTimeLabel = DateFormat.Hm(l10n.localeName).format(closingAt);
    final closingHint = switch (settings.closingPreset) {
      DayClosingPreset.onWaking => l10n.dayClosingHintOnWaking(
        closingTimeLabel,
      ),
      DayClosingPreset.afterDinner => l10n.dayClosingHintAfterDinner(
        closingTimeLabel,
      ),
      DayClosingPreset.beforeBed => l10n.dayClosingHintBeforeBed(
        closingTimeLabel,
      ),
      DayClosingPreset.custom => l10n.dayClosingHintCustom(closingTimeLabel),
    };

    Future<void> pickClosingTime() async {
      final current = parseHhMm(settings.closingTime) ?? (21, 30);
      final picked = await showSystemTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: current.$1, minute: current.$2),
      );
      if (picked == null) return;
      update(
        settings.copyWith(
          closingPreset: DayClosingPreset.custom,
          closingTime: formatHhMm(picked.hour, picked.minute),
        ),
      );
    }

    String presetLabel(DayClosingPreset preset) => switch (preset) {
      DayClosingPreset.onWaking => l10n.dayClosingPresetOnWaking,
      DayClosingPreset.afterDinner => l10n.dayClosingPresetAfterDinner,
      DayClosingPreset.beforeBed => l10n.dayClosingPresetBeforeBed,
      DayClosingPreset.custom =>
        settings.closingPreset == DayClosingPreset.custom
            ? timeLabel(settings.closingTime)
            : l10n.dayClosingPresetCustom,
    };
    final throughout = settings.mode == CheckInReminderMode.throughoutDay;

    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(
              AppIcons.notifications,
              color: AppColors.primary,
            ),
            title: Text(
              l10n.checkInRemindersTitle,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              l10n.checkInRemindersSubtitle,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            value: settings.enabled,
            onChanged: (value) => update(settings.copyWith(enabled: value)),
          ),
          if (settings.enabled) ...[
            const SizedBox(height: 8),
            Text(
              l10n.checkInRemindersModeLabel,
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                GlassChip(
                  label: l10n.checkInRemindersModeThroughout,
                  selected: throughout,
                  onTap: () => update(
                    settings.copyWith(mode: CheckInReminderMode.throughoutDay),
                  ),
                ),
                GlassChip(
                  label: l10n.checkInRemindersModeOnce,
                  selected: !throughout,
                  onTap: () => update(
                    settings.copyWith(mode: CheckInReminderMode.oncePerDay),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              throughout
                  ? l10n.checkInRemindersModeThroughoutHint
                  : l10n.checkInRemindersModeOnceHint,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            const SizedBox(height: 16),
            Text(l10n.dayClosingLabel, style: theme.textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in DayClosingPreset.values)
                  GlassChip(
                    label: presetLabel(preset),
                    selected: settings.closingPreset == preset,
                    avatar: preset == DayClosingPreset.custom
                        ? const Icon(Icons.schedule_rounded, size: 16)
                        : null,
                    onTap: preset == DayClosingPreset.custom
                        ? pickClosingTime
                        : () =>
                              update(settings.copyWith(closingPreset: preset)),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              closingHint,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ],
          if (settings.enabled && throughout) ...[
            const SizedBox(height: 16),
            Text(
              l10n.checkInRemindersFixedLabel,
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final time in settings.fixedTimes)
                  Semantics(
                    button: true,
                    label: l10n.checkInRemindersRemoveTime(timeLabel(time)),
                    child: GlassChip(
                      label: timeLabel(time),
                      selected: true,
                      avatar: const Icon(Icons.close_rounded, size: 16),
                      onTap: () => update(
                        settings.copyWith(
                          fixedTimes: [
                            for (final t in settings.fixedTimes)
                              if (t != time) t,
                          ],
                        ),
                      ),
                    ),
                  ),
                if (settings.fixedTimes.length <
                    CheckInReminderSettings.maxFixedTimes)
                  GlassChip(
                    label: l10n.checkInRemindersAddTime,
                    selected: false,
                    avatar: const Icon(Icons.add_rounded, size: 16),
                    onTap: addTime,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              l10n.checkInRemindersRandomLabel,
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 2),
            Text(
              l10n.checkInRemindersRandomHint,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (
                  var count = 0;
                  count <= CheckInReminderSettings.maxRandomPerDay;
                  count++
                )
                  GlassChip(
                    label: count == 0
                        ? l10n.checkInRemindersRandomNone
                        : '$count',
                    selected: settings.randomPerDay == count,
                    onTap: () => update(settings.copyWith(randomPerDay: count)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              l10n.checkInReminderSkipNote,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ],
          if (settings.enabled) ...[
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
