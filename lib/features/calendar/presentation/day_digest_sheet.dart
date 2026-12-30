import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/widgets/async_placeholders.dart';
import '../../medications/domain/medication_log.dart';
import '../../routine_mood/domain/mood_entry.dart';
import '../../routine_mood/presentation/routine_snapshot_card.dart';
import '../../state_of_mind/domain/state_of_mind_associations.dart';
import '../../state_of_mind/domain/state_of_mind_labels.dart';
import '../../medications/presentation/providers/dose_heart_rate_provider.dart';
import 'day_digest_providers.dart';
import 'day_timeline_view.dart';

Future<void> showDayDigestSheet(BuildContext context, DateTime day) {
  return showLumenSheet<void>(
    context: context,
    builder: (context) => LumenKeyboardInset(
      padHomeIndicator: false,
      child: DayDigestSheet(day: day),
    ),
  );
}

class DayDigestSheet extends ConsumerWidget {
  const DayDigestSheet({super.key, required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(appLocalizationsProvider);
    final lang = ref.watch(activeLocaleProvider).languageCode;
    final digestAsync = ref.watch(dayDigestProvider(day));
    final label = DateFormat.yMMMMEEEEd(l10n.localeName).format(day);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return LumenSheetPanel(
          child: Column(
            children: [
              const LumenSheetHandle(),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.screenH,
                    0,
                    AppSpacing.screenH,
                    AppSpacing.sheetBottom +
                        MediaQuery.viewPaddingOf(context).bottom,
                  ),
                  children: [
                    Text(label, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      l10n.dayDigestTitle,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.section),
                    _Section(
                      title: l10n.timelineTitle,
                      child: DayTimelineView(day: day),
                    ),
                    const SizedBox(height: AppSpacing.section),
                    digestAsync.when(
                      loading: () => const FormSkeleton(),
                      error: (err, _) => Text(l10n.errorWithDetails('$err')),
                      data: (digest) {
                        if (digest.isEmpty) {
                          return Text(l10n.dayDigestEmpty);
                        }
                        final heart =
                            ref.watch(doseHeartRateProvider(day)).valueOrNull ??
                            const <String, DoseHeartRate>{};
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _Section(
                              title: l10n.dayDigestCheckInsTitle,
                              child: digest.checkIns.isEmpty
                                  ? Text(l10n.dayDigestCheckInsEmpty)
                                  : Column(
                                      children: [
                                        for (final entry in digest.checkIns)
                                          _CheckInTile(
                                            entry: entry,
                                            closingLabel: l10n.dayClosingLabel,
                                            languageCode: lang,
                                            noteLabel: l10n.dayDigestNoteLabel,
                                            isDark: isDark,
                                            intakeLabel: (tags) => [
                                              if (tags.contains(
                                                IntakeTag.caffeine,
                                              ))
                                                l10n.checkInCaffeineChip,
                                              if (tags.contains(
                                                IntakeTag.alcohol,
                                              ))
                                                l10n.checkInAlcoholChip,
                                            ].join(' · '),
                                          ),
                                      ],
                                    ),
                            ),
                            const SizedBox(height: AppSpacing.section),
                            _Section(
                              title: l10n.dayDigestSomTitle,
                              child: digest.latestStateOfMind == null
                                  ? Text(l10n.dayDigestSomEmpty)
                                  : _SomBlock(
                                      labels: digest.latestStateOfMind!.labels,
                                      associations: digest
                                          .latestStateOfMind!
                                          .associations,
                                      languageCode: lang,
                                    ),
                            ),
                            const SizedBox(height: AppSpacing.section),
                            _Section(
                              title: l10n.dayDigestRoutineTitle,
                              child: digest.snapshots.isEmpty
                                  ? Text(l10n.dayDigestRoutineEmpty)
                                  : Column(
                                      children: [
                                        for (final snapshot in digest.snapshots)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 12,
                                            ),
                                            child: RoutineSnapshotCard(
                                              snapshot: snapshot,
                                              showDate: true,
                                            ),
                                          ),
                                      ],
                                    ),
                            ),
                            const SizedBox(height: AppSpacing.section),
                            _Section(
                              title: l10n.dayDigestMedsTitle,
                              child: digest.medicationLogs.isEmpty
                                  ? Text(l10n.dayDigestMedsEmpty)
                                  : Column(
                                      children: [
                                        for (final log in digest.medicationLogs)
                                          _MedTile(
                                            log: log,
                                            isDark: isDark,
                                            l10n: l10n,
                                            heart: heart[log.id],
                                          ),
                                      ],
                                    ),
                            ),
                            const SizedBox(height: AppSpacing.section),
                            _Section(
                              title: l10n.dayDigestTasksTitle,
                              child: digest.completedTaskTitles.isEmpty
                                  ? Text(l10n.dayDigestTasksEmpty)
                                  : Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        for (final title
                                            in digest.completedTaskTitles)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 6,
                                            ),
                                            child: Row(
                                              children: [
                                                const Icon(
                                                  AppIcons.tasks,
                                                  size: 18,
                                                  color: AppColors.primary,
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(child: Text(title)),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

class _CheckInTile extends StatelessWidget {
  const _CheckInTile({
    required this.entry,
    required this.closingLabel,
    required this.languageCode,
    required this.noteLabel,
    required this.isDark,
    required this.intakeLabel,
  });

  final String Function(Set<IntakeTag> tags) intakeLabel;
  final MoodEntry entry;

  /// "Fechamento do dia", ao lado da hora do check-in que fecha o dia.
  final String closingLabel;
  final String languageCode;
  final String Function(String note) noteLabel;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final time = DateFormat.Hm(
      Localizations.localeOf(context).toString(),
    ).format(entry.timestamp);
    final labels = entry.emotionLabels
        .map((id) => StateOfMindLabels.label(id, languageCode))
        .where((t) => t.isNotEmpty)
        .join(', ');
    final note = entry.note?.trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(AppIcons.forValence(entry.valence), color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.isDayClosing ? '$time · $closingLabel' : time,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                if (labels.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(labels),
                ],
                if (entry.intakeTags.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    intakeLabel(entry.intakeTags),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                if (note != null && note.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    noteLabel(note),
                    style: TextStyle(
                      color: isDark
                          ? AppColors.textMutedDark
                          : AppColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SomBlock extends StatelessWidget {
  const _SomBlock({
    required this.labels,
    required this.associations,
    required this.languageCode,
  });

  final Set<String> labels;
  final Set<String> associations;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final labelText = labels
        .map((id) => StateOfMindLabels.label(id, languageCode))
        .where((t) => t.isNotEmpty)
        .join(', ');
    final assocText = associations
        .map((id) => StateOfMindAssociations.label(id, languageCode))
        .where((t) => t.isNotEmpty)
        .join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (labelText.isNotEmpty) Text(labelText),
        if (assocText.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(assocText, style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    );
  }
}

class _MedTile extends StatelessWidget {
  const _MedTile({
    required this.log,
    required this.isDark,
    required this.l10n,
    this.heart,
  });

  final MedicationLog log;
  final bool isDark;
  final AppLocalizations l10n;
  final DoseHeartRate? heart;

  @override
  Widget build(BuildContext context) {
    final time = DateFormat.Hm().format(log.scheduledTime);
    final status = log.isTaken && log.takenAt != null
        ? DateFormat.Hm().format(log.takenAt!)
        : time;
    final row = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(
            AppIcons.medication,
            size: 20,
            color: log.isTaken
                ? AppColors.primary
                : (isDark ? AppColors.textMutedDark : AppColors.textMuted),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(log.medicationName)),
          if (log.source == MedicationLogSource.appleHealth) ...[
            Semantics(
              label: l10n.doseFromHealthLabel,
              child: Icon(
                AppIcons.health,
                size: 14,
                color: isDark ? AppColors.textMutedDark : AppColors.textMuted,
              ),
            ),
            const SizedBox(width: 4),
          ],
          Text(status, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
    final hr = heart;
    if (hr == null) return row;
    final muted = isDark ? AppColors.textMutedDark : AppColors.textMuted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row,
        Padding(
          padding: const EdgeInsets.only(left: 28, bottom: 8),
          child: Text(
            hr.restingBpm == null
                ? l10n.doseHeartRateNoRest(
                    hr.summary.maxBpm.round(),
                    hr.summary.averageBpm.round(),
                  )
                : l10n.doseHeartRate(
                    hr.summary.maxBpm.round(),
                    hr.summary.averageBpm.round(),
                    hr.restingBpm!.round(),
                  ),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: hr.isPeak ? AppColors.warning : muted,
              fontWeight: hr.isPeak ? FontWeight.w600 : null,
            ),
          ),
        ),
      ],
    );
  }
}
