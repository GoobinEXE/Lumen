import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/locale_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/responsive.dart';
import '../../domain/continuous_use.dart';
import '../../domain/medication.dart';
import '../../domain/medication_catalog.dart';
import '../providers/medication_providers.dart';
import 'catalog_info_panel.dart';

/// Remédio de efeito contínuo: em vez de pico, mostra a constância dos
/// últimos 7 dias e, nas primeiras semanas, quando o efeito pleno costuma vir.
class ContinuousEffectRow extends ConsumerWidget {
  const ContinuousEffectRow({
    super.key,
    required this.medication,
    required this.profile,
  });

  final Medication medication;
  final ContinuousEffectProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(appLocalizationsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final logs =
        ref.watch(medicationLogsHistoryProvider).valueOrNull ?? const [];
    final use = continuousUseOf(
      medicationId: medication.id,
      logs: logs,
      now: DateTime.now(),
    );
    final muted = AppColors.mutedText(isDark);
    final rail = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.07);
    final week = use.weekOfUse;
    final noting = week != null && week <= profile.noteWeeks;

    final lines = [
      l10n.continuousTakenDays(use.daysTaken),
      if (noting)
        '${l10n.continuousWeekOfRecords(week)} '
            '${continuousNoteText(l10n, profile.note)}'
      else
        l10n.continuousSteadyNote,
    ];

    return Semantics(
      container: true,
      label: '${l10n.continuousTitle}. ${lines.join('. ')}',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 8,
                  runSpacing: 2,
                  children: [
                    Text(
                      l10n.continuousTitle,
                      style: const TextStyle(
                        fontSize: kMinBodySecondary,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      lines.first,
                      style: TextStyle(
                        fontSize: kMinBodySecondary,
                        color: muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (var i = 0; i < use.lastDays.length; i++) ...[
                    if (i > 0) const SizedBox(width: 4),
                    Expanded(
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: use.lastDays[i] ? AppColors.primary : rail,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(
                lines.last,
                style: TextStyle(
                  fontSize: kMinBodySecondary,
                  height: 1.35,
                  color: muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
