import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:noa/integrations/health/models/sleep_record.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../profile/data/user_profile_repository.dart';
import '../domain/bedtime.dart';

/// Linha do card de Sono: a que horas a pessoa dormiu na última noite contra
/// a hora planejada do Perfil e, com 3 noites ou mais, quantas ficaram até
/// 30 min do planejado. Sem hora de dormir no Perfil, nada aparece.
class BedtimePlanSummary extends ConsumerWidget {
  const BedtimePlanSummary({super.key, required this.lastNight});

  final SleepRecord lastNight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sleepTime = ref.watch(
      userProfileProvider.select((p) => p.rhythm.sleepTime),
    );
    final last = bedtimeNightFor(lastNight.bedtime, sleepTime);
    if (last == null) return const SizedBox.shrink();

    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final muted = AppColors.mutedText(theme.brightness == Brightness.dark);
    final hm = DateFormat.Hm(l10n.localeName);
    final history = ref.watch(sleepHistoryProvider).valueOrNull ?? [lastNight];
    final nights = bedtimeNights(
      onsets: [for (final night in history) night.bedtime],
      sleepTime: sleepTime,
      today: DateTime.now(),
    );
    final onPlan = nights.where((n) => n.onPlan).length;

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.sleepPlanVsActual(
              hm.format(last.actual),
              hm.format(last.planned),
            ),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          if (nights.length >= 3)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l10n.sleepRegularityWeek(onPlan, nights.length),
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ),
        ],
      ),
    );
  }
}
