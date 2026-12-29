import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/l10n_labels.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/async_placeholders.dart';
import '../../calm/domain/calm_session.dart';
import '../../calm/domain/calm_technique.dart';
import '../../calm/presentation/calm_copy.dart';
import '../../hyperfocus_expenses/presentation/expense_format.dart';
import '../../hyperfocus_expenses/presentation/expense_providers.dart';
import '../../unstuck_assistant/domain/unstuck_context.dart';
import '../../unstuck_assistant/presentation/unstuck_copy.dart';
import '../domain/day_timeline.dart';
import 'day_timeline_providers.dart';

IconData timelineIcon(TimelineEventType type) => switch (type) {
  TimelineEventType.sleepWake => AppIcons.sunrise,
  TimelineEventType.medicationDose => AppIcons.medication,
  TimelineEventType.calendarEvent => AppIcons.calendar,
  TimelineEventType.taskCompleted => AppIcons.tasks,
  TimelineEventType.moodCheckin => AppIcons.checkin,
  TimelineEventType.unstuckTriggered => AppIcons.unstuck,
  TimelineEventType.calmSession => AppIcons.calm,
  TimelineEventType.impulseExpense => Icons.shopping_bag_outlined,
};

String timelineText(AppLocalizations l10n, DayTimelineEvent e) {
  final money = expenseCurrency(l10n.localeName);
  return switch (e.eventType) {
    TimelineEventType.sleepWake => l10n.timelineWake,
    TimelineEventType.medicationDose => l10n.timelineDose(e.title),
    TimelineEventType.calendarEvent =>
      e.title.isEmpty ? l10n.timelineCalendarUntitled : e.title,
    TimelineEventType.taskCompleted => l10n.timelineTaskDone(e.title),
    TimelineEventType.moodCheckin => l10n.timelineCheckIn(
      checkInValenceLabel(l10n, (e.value ?? 3).toInt()),
    ),
    TimelineEventType.unstuckTriggered => [
      e.value == 1 ? l10n.timelineUnstuckDone : l10n.timelineUnstuckOpened,
      ?UnstuckContext.fromName(e.detail)?.label(l10n),
    ].join(' · '),
    TimelineEventType.calmSession => _calmText(l10n, e),
    TimelineEventType.impulseExpense =>
      e.title.isEmpty
          ? l10n.timelineExpense(money.format(e.value ?? 0))
          : l10n.timelineExpenseNamed(money.format(e.value ?? 0), e.title),
  };
}

String _calmText(AppLocalizations l10n, DayTimelineEvent e) {
  final technique = CalmTechnique.fromName(e.title) ?? CalmTechnique.longExhale;
  final answer = CalmAnswer.fromName(e.detail);
  return [
    l10n.timelineCalm(technique.label(l10n)),
    if (answer != null)
      l10n.timelineCalmAfter(answer.label(l10n).toLowerCase()),
  ].join(' · ');
}

/// Linha de 24 h do Raio-X do dia (CAL03), com os compromissos de dia
/// inteiro do aparelho no topo.
class DayTimelineView extends ConsumerWidget {
  const DayTimelineView({super.key, required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = ref.watch(appLocalizationsProvider);
    final timelineAsync = ref.watch(dayTimelineProvider(day));
    final allDay = allDayEventsOn(
      ref.watch(deviceEventsProvider((day, 1))).valueOrNull ?? const [],
      day,
    );
    final untimedExpenses = untimedExpensesOn(
      ref.watch(expensesProvider).valueOrNull ?? const [],
      day,
    );
    final money = expenseCurrency(l10n.localeName);
    final muted = AppColors.mutedText(isDark);
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;
    final hm = DateFormat.Hm(l10n.localeName);

    return timelineAsync.when(
      loading: () => const FormSkeleton(),
      error: (err, _) => Text(l10n.errorWithDetails('$err')),
      data: (events) {
        if (events.isEmpty && allDay.isEmpty && untimedExpenses.isEmpty) {
          return Text(l10n.timelineEmpty);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final e in allDay)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Icon(AppIcons.calendar, size: 18, color: muted),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.timelineAllDay(
                          e.title.isEmpty
                              ? l10n.timelineCalendarUntitled
                              : e.title,
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            for (final e in untimedExpenses)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Icon(
                      timelineIcon(TimelineEventType.impulseExpense),
                      size: 18,
                      color: muted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.timelineExpenseUntimed(
                          e.title.isEmpty
                              ? l10n.timelineExpense(
                                  money.format(e.estimatedCost),
                                )
                              : l10n.timelineExpenseNamed(
                                  money.format(e.estimatedCost),
                                  e.title,
                                ),
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            for (var i = 0; i < events.length; i++)
              Semantics(
                container: true,
                label:
                    '${hm.format(events[i].timestamp)}, '
                    '${timelineText(l10n, events[i])}',
                excludeSemantics: true,
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: 48,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            hm.format(events[i].timestamp),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: muted,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Column(
                        children: [
                          Icon(
                            timelineIcon(events[i].eventType),
                            size: 18,
                            color: switch (events[i].eventType) {
                              TimelineEventType.unstuckTriggered =>
                                AppColors.unstuck,
                              TimelineEventType.calmSession => calmInk(isDark),
                              _ => accent,
                            },
                          ),
                          if (i < events.length - 1)
                            Expanded(
                              child: Container(
                                width: 2,
                                margin: const EdgeInsets.symmetric(vertical: 2),
                                color: muted.withValues(alpha: 0.25),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(timelineText(l10n, events[i])),
                              if (events[i].end != null)
                                Text(
                                  l10n.timelineUntil(hm.format(events[i].end!)),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: muted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
