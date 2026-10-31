import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../integrations/system/system_alarm.dart';
import '../../integrations/system/system_settings.dart';
import '../notifications/reminder_level.dart';
import '../providers.dart';
import '../theme/app_colors.dart';
import 'glass_chip.dart';

/// Seletor do nível do aviso, o mesmo para remédio e tarefa.
class ReminderLevelPicker extends ConsumerWidget {
  const ReminderLevelPicker({
    super.key,
    required this.l10n,
    required this.value,
    required this.onChanged,
  });

  final AppLocalizations l10n;
  final ReminderLevel value;
  final ValueChanged<ReminderLevel> onChanged;

  static String label(AppLocalizations l10n, ReminderLevel level) {
    switch (level) {
      case ReminderLevel.notification:
        return l10n.reminderLevelNotification;
      case ReminderLevel.highlighted:
        return l10n.reminderLevelHighlighted;
      case ReminderLevel.alarm:
        return l10n.reminderLevelAlarm;
    }
  }

  static String hint(AppLocalizations l10n, ReminderLevel level) {
    switch (level) {
      case ReminderLevel.notification:
        return l10n.reminderLevelNotificationHint;
      case ReminderLevel.highlighted:
        return l10n.reminderLevelHighlightedHint;
      case ReminderLevel.alarm:
        return l10n.reminderLevelAlarmHint;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = AppColors.mutedText(theme.brightness == Brightness.dark);
    final denied = value == ReminderLevel.alarm &&
        ref.watch(systemAlarmStatusProvider).value == SystemAlarmStatus.denied;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.reminderLevelLabel, style: theme.textTheme.labelLarge),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final level in ReminderLevel.values)
              GlassChip(
                label: label(l10n, level),
                selected: value == level,
                onTap: () => onChanged(level),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Semantics(
          liveRegion: true,
          child: Text(
            denied ? l10n.reminderLevelAlarmDenied : hint(l10n, value),
            style: TextStyle(fontSize: 12, color: muted),
          ),
        ),
        if (denied)
          TextButton(
            onPressed: () => SystemSettings().open(SystemSettingsTarget.app),
            child: Text(l10n.reminderLevelOpenSettings),
          ),
      ],
    );
  }
}
