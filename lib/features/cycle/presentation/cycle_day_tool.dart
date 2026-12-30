import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../profile/data/user_profile_repository.dart';
import '../domain/cycle.dart';
import 'cycle_section.dart';

/// Modo do bloco do ciclo no Dia, a partir do perfil e do que está salvo.
final cycleDayModeProvider = Provider<CycleDayMode>((ref) {
  final cycle = ref.watch(cycleProvider);
  return cycleDayMode(
    biologicalSex: ref.watch(userProfileProvider).biologicalSex,
    enabled: cycle.enabled,
    promptAnswered: cycle.promptAnswered,
  );
});

/// Ferramenta curta do ciclo no Dia: a pergunta de uma vez só, ou o dia e
/// a fase estimada com o atalho "Começou hoje". O histórico e o cruzamento
/// com o foco ficam no Perfil.
class CycleDayTool extends ConsumerWidget {
  const CycleDayTool({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final muted = AppColors.mutedText(theme.brightness == Brightness.dark);
    final mode = ref.watch(cycleDayModeProvider);
    final notifier = ref.read(cycleProvider.notifier);
    final buttonStyle = OutlinedButton.styleFrom(
      minimumSize: const Size(0, kMinTapTarget),
    );

    if (mode == CycleDayMode.prompt) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.cyclePromptBody, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 4),
          Text(
            l10n.cyclePrivacyNote,
            style: TextStyle(fontSize: kMinBodySecondary, color: muted),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size(0, kMinTapTarget),
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  notifier.setEnabled(true);
                },
                child: Text(l10n.cyclePromptYes),
              ),
              OutlinedButton(
                style: buttonStyle,
                onPressed: () {
                  HapticFeedback.selectionClick();
                  notifier.dismissPrompt();
                },
                child: Text(l10n.cyclePromptLater),
              ),
            ],
          ),
        ],
      );
    }

    final cycle = ref.watch(cycleProvider);
    final today = ref.watch(lumenTodayProvider);
    final reading = cycleReadingOn(cycle.starts, today);
    final markedToday = cycle.starts.contains(today);

    Future<void> pickOtherDay() async {
      final picked = await showDatePicker(
        context: context,
        initialDate: today,
        firstDate: DateTime(today.year - 2),
        lastDate: today,
      );
      if (picked == null) return;
      HapticFeedback.selectionClick();
      await notifier.addStart(picked);
    }

    final status = reading == null
        ? l10n.cycleNoReading
        : l10n.cycleDayShort(
            reading.cycleDay,
            cyclePhaseLabel(l10n, reading.phase),
          );
    final last = cycle.starts.isEmpty ? null : cycle.starts.last;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            status,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (reading != null && last != null) ...[
          const SizedBox(height: 2),
          Text(
            l10n.cycleDayHint(
              DateFormat.MMMd(l10n.localeName).format(last),
              reading.averageLength,
            ),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (markedToday)
              OutlinedButton.icon(
                style: buttonStyle,
                onPressed: () {
                  HapticFeedback.selectionClick();
                  notifier.removeStart(today);
                },
                icon: const Icon(Icons.undo_rounded, size: 18),
                label: Text(l10n.cycleUndoToday),
              )
            else
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size(0, kMinTapTarget),
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  notifier.addStart(today);
                },
                icon: const Icon(Icons.water_drop_outlined, size: 18),
                label: Text(l10n.cycleStartedToday),
              ),
            OutlinedButton(
              style: buttonStyle,
              onPressed: pickOtherDay,
              child: Text(l10n.cycleStartedOtherDay),
            ),
          ],
        ),
      ],
    );
  }
}
