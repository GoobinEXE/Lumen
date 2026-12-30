import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/localization/l10n_labels.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../state_of_mind/domain/state_of_mind_labels.dart';
import '../domain/routine_snapshot.dart';

class RoutineSnapshotCard extends StatelessWidget {
  const RoutineSnapshotCard({
    super.key,
    required this.snapshot,
    this.showDate = false,
  });

  final RoutineSnapshot snapshot;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final locale = l10n.localeName;
    final clock = DateFormat('HH:mm', locale).format(snapshot.savedAt);
    final when = showDate
        ? '${DateFormat.yMMMd(locale).format(snapshot.savedAt)} · $clock'
        : clock;
    final anchor = snapshot.mainFocusAnchor.trim().isEmpty
        ? l10n.exportRoutineAnchorEmpty
        : snapshot.mainFocusAnchor.trim();
    final habits = snapshot.completedHabits.toList()..sort();
    // Card de check-in leva o humor; card de nota não tem SoM.
    final som = snapshot.stateOfMind;
    final kind = som == null ? l10n.dayCardNoteKind : l10n.checkinSectionTitle;
    final emotions = som == null
        ? ''
        : som.labels
              .map((id) => StateOfMindLabels.label(id, locale.split('_').first))
              .where((t) => t.isNotEmpty)
              .join(', ');
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;

    return SizedBox(
      width: double.infinity,
      child: GlassSurface(
        padding: const EdgeInsets.all(AppSpacing.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: when,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextSpan(
                    text: ' · $kind',
                    style: TextStyle(color: muted, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            if (som != null) ...[
              Text(
                emotions.isEmpty
                    ? som.valenceLabel(l10n)
                    : '${som.valenceLabel(l10n)} · $emotions',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                anchor,
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              ),
            ] else
              Text(anchor, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              l10n.exportRoutineWater(snapshot.waterGlasses),
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
            const SizedBox(height: 4),
            Text(
              habits.isEmpty
                  ? l10n.exportRoutineHabitsNone
                  : l10n.exportRoutineHabits(habits.join(', ')),
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
            if (snapshot.eveningReflection.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                l10n.exportRoutineReflection(snapshot.eveningReflection.trim()),
                style: theme.textTheme.bodyMedium,
              ),
            ],
            if ((snapshot.therapistNotes?.trim().isNotEmpty ?? false)) ...[
              const SizedBox(height: 8),
              Text(
                l10n.exportRoutineNotes(snapshot.therapistNotes!.trim()),
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
