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
import '../data/check_in_reminder_prefs.dart';
import '../domain/check_in_reminder_settings.dart';

/// Card de Ajustes: liga os lembretes de check-in, os horários fixos e
/// quantos horários sorteados entram por dia.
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
