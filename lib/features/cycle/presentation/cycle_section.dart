import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../profile/presentation/profile_sections.dart';
import '../data/cycle_repository.dart';
import '../domain/cycle.dart';

class CycleState {
  const CycleState({
    required this.enabled,
    required this.starts,
    this.promptAnswered = false,
  });

  final bool enabled;
  final List<DateTime> starts;
  final bool promptAnswered;

  CycleState copyWith({
    bool? enabled,
    List<DateTime>? starts,
    bool? promptAnswered,
  }) => CycleState(
    enabled: enabled ?? this.enabled,
    starts: starts ?? this.starts,
    promptAnswered: promptAnswered ?? this.promptAnswered,
  );
}

class CycleNotifier extends StateNotifier<CycleState> {
  CycleNotifier(this._repo)
    : super(
        CycleState(
          enabled: _repo.enabled,
          starts: _repo.readStarts(),
          promptAnswered: _repo.promptAnswered,
        ),
      );

  final CycleRepository _repo;

  Future<void> setEnabled(bool value) async {
    await _repo.setEnabled(value);
    state = state.copyWith(enabled: value, promptAnswered: true);
  }

  Future<void> dismissPrompt() async {
    await _repo.dismissPrompt();
    state = state.copyWith(promptAnswered: true);
  }

  Future<void> addStart(DateTime day) async {
    final starts = await _repo.addStart(day);
    state = state.copyWith(starts: starts);
  }

  Future<void> removeStart(DateTime day) async {
    final starts = await _repo.removeStart(day);
    state = state.copyWith(starts: starts);
  }
}

final cycleProvider = StateNotifierProvider<CycleNotifier, CycleState>((ref) {
  return CycleNotifier(CycleRepository(ref.watch(sharedPreferencesProvider)));
});

String cyclePhaseLabel(AppLocalizations l10n, CyclePhase phase) =>
    switch (phase) {
      CyclePhase.menstrual => l10n.cyclePhaseMenstrual,
      CyclePhase.follicular => l10n.cyclePhaseFollicular,
      CyclePhase.ovulatory => l10n.cyclePhaseOvulatory,
      CyclePhase.luteal => l10n.cyclePhaseLuteal,
      CyclePhase.lateLuteal => l10n.cyclePhaseLateLuteal,
    };

/// Ciclo menstrual opt-in (J1), só no aparelho. A pessoa marca o início da
/// menstruação; o Lumen estima a fase pela média e cruza com o foco.
class ProfileCycleSection extends ConsumerWidget {
  const ProfileCycleSection({super.key});

  Future<void> _pickStart(BuildContext context, WidgetRef ref) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
    );
    if (picked == null) return;
    HapticFeedback.selectionClick();
    await ref.read(cycleProvider.notifier).addStart(picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = ref.watch(appLocalizationsProvider);
    final cycle = ref.watch(cycleProvider);
    final muted = AppColors.mutedText(isDark);
    final reading = cycleReadingOn(cycle.starts, DateTime.now());
    final split = cycleFocusSplit(
      cycle.starts,
      ref.watch(moodEntriesProvider).valueOrNull ?? const [],
    );
    final recent = cycle.starts.reversed.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ProfileSectionLabel(text: l10n.cycleSectionTitle),
        GlassSurface(
          padding: const EdgeInsets.all(AppSpacing.card),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                toggled: cycle.enabled,
                label: l10n.cycleToggle,
                child: SwitchListTile.adaptive(
                  applyCupertinoTheme: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.cycleToggle),
                  subtitle: Text(l10n.cycleToggleHelp),
                  value: cycle.enabled,
                  onChanged: (value) {
                    HapticFeedback.selectionClick();
                    ref.read(cycleProvider.notifier).setEnabled(value);
                  },
                ),
              ),
              if (cycle.enabled) ...[
                const SizedBox(height: 8),
                Text(
                  reading == null
                      ? l10n.cycleNoReading
                      : l10n.cycleReading(
                          reading.cycleDay,
                          cyclePhaseLabel(l10n, reading.phase),
                          reading.averageLength,
                        ),
                  style: theme.textTheme.bodyMedium,
                ),
                if (split.hasEnoughData) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.cycleFocusSplit(
                      split.lateLutealLowFocus,
                      split.lateLutealCheckIns,
                      split.otherLowFocus,
                      split.otherCheckIns,
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 8),
                for (final day in recent)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.cycleStartOn(
                            DateFormat.yMMMd(l10n.localeName).format(day),
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.cycleRemoveStart,
                        constraints: const BoxConstraints(
                          minWidth: kMinTapTarget,
                          minHeight: kMinTapTarget,
                        ),
                        icon: Icon(Icons.close_rounded, size: 18, color: muted),
                        onPressed: () =>
                            ref.read(cycleProvider.notifier).removeStart(day),
                      ),
                    ],
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, kMinTapTarget),
                      padding: const EdgeInsets.only(right: 12),
                    ),
                    onPressed: () => _pickStart(context, ref),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(l10n.cycleAddStart),
                  ),
                ),
                Text(
                  l10n.cyclePrivacyNote,
                  style: TextStyle(fontSize: kMinBodySecondary, color: muted),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
