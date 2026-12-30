import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../calendar/presentation/day_digest_sheet.dart';
import '../../hyperfocus_expenses/presentation/expense_providers.dart';
import '../../unstuck_assistant/presentation/unstuck_providers.dart';
import '../domain/atypical_days.dart';

String atypicalReasonLabel(AppLocalizations l10n, AtypicalReason reason) =>
    switch (reason) {
      AtypicalReason.lowMood => l10n.atypicalLowMood,
      AtypicalReason.paralyzed => l10n.atypicalParalyzed,
      AtypicalReason.sensoryOverload => l10n.atypicalOverload,
      AtypicalReason.repeatedUnstuck => l10n.atypicalUnstuck,
      AtypicalReason.expense => l10n.atypicalExpense,
    };

/// Anatomia dos dias atípicos (H4): os dias do período que saíram da curva,
/// com o motivo. O toque abre o Raio-X daquele dia.
class AtypicalDaysSection extends ConsumerWidget {
  const AtypicalDaysSection({super.key, required this.periodDays});

  final int periodDays;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = ref.watch(appLocalizationsProvider);
    final now = DateTime.now();
    final end = DateTime(now.year, now.month, now.day + 1);
    final start = end.subtract(Duration(days: periodDays));
    final days = findAtypicalDays(
      start: start,
      end: end,
      checkIns: ref.watch(moodEntriesProvider).valueOrNull ?? const [],
      unstuck: ref.watch(unstuckSessionsProvider),
      expenses: ref.watch(expensesProvider).valueOrNull ?? const [],
    );
    final muted = AppColors.mutedText(isDark);

    return GlassSurface(
      padding: const EdgeInsets.all(AppSpacing.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.atypicalTitle,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.atypicalSubtitle(periodDays),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (days.isEmpty)
            Text(l10n.atypicalEmpty, style: theme.textTheme.bodyMedium)
          else
            for (final day in days.take(10))
              InkWell(
                borderRadius: BorderRadius.circular(AppRadii.input),
                onTap: () => showDayDigestSheet(context, day.day),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              DateFormat.MMMEd(l10n.localeName).format(day.day),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              [
                                for (final r in AtypicalReason.values)
                                  if (day.reasons.contains(r))
                                    atypicalReasonLabel(l10n, r),
                              ].join(' · '),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(AppIcons.chevron, color: muted),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
