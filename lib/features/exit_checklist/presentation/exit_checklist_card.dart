import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/providers.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/responsive.dart';
import '../data/exit_checklist_repository.dart';
import '../domain/exit_checklist.dart';
import '../domain/exit_widget.dart';
import 'exit_widget_providers.dart';
import 'exit_widget_sheet.dart';

final exitChecklistRepositoryProvider = Provider<ExitChecklistRepository>((
  ref,
) {
  return ExitChecklistRepository(ref.watch(sharedPreferencesProvider));
});

/// O checklist zera quando o dia da pessoa vira (no sono), não à meia-noite.
class ExitChecklistNotifier extends StateNotifier<ExitChecklistState> {
  ExitChecklistNotifier(this._repo, this._today) : super(_repo.read(_today()));

  final ExitChecklistRepository _repo;
  final DateTime Function() _today;

  Future<void> toggle(ExitItem item) async {
    final next = state.forDay(_today()).toggle(item);
    state = next;
    await _repo.save(next);
  }

  Future<void> clear() async {
    final next = state.forDay(_today()).clear(at: DateTime.now());
    state = next;
    await _repo.save(next);
  }

  /// Aplica os toques feitos no widget da tela de início. Repetir a mesma
  /// lista não muda nada.
  Future<void> applyWidgetTaps(
    List<ExitWidgetTap> taps, {
    required DateTime today,
    required DateTime Function(DateTime moment) dayOf,
  }) async {
    final current = state.forDay(today);
    final next = applyExitWidgetTaps(current, taps, dayOf: dayOf);
    if (identical(next, current)) return;
    state = next;
    await _repo.save(next);
  }
}

final exitChecklistProvider =
    StateNotifierProvider<ExitChecklistNotifier, ExitChecklistState>((ref) {
      return ExitChecklistNotifier(
        ref.watch(exitChecklistRepositoryProvider),
        () => ref.read(lumenTodayProvider),
      );
    });

IconData exitItemIcon(ExitItem item) => switch (item) {
  ExitItem.keys => Icons.key_outlined,
  ExitItem.wallet => Icons.account_balance_wallet_outlined,
  ExitItem.phone => AppIcons.phone,
  ExitItem.headphones => AppIcons.headphones,
  ExitItem.medication => AppIcons.medication,
  ExitItem.glasses => Icons.visibility_outlined,
};

String exitItemLabel(AppLocalizations l10n, ExitItem item) => switch (item) {
  ExitItem.keys => l10n.exitItemKeys,
  ExitItem.wallet => l10n.exitItemWallet,
  ExitItem.phone => l10n.exitItemPhone,
  ExitItem.headphones => l10n.exitItemHeadphones,
  ExitItem.medication => l10n.exitItemMedication,
  ExitItem.glasses => l10n.exitItemGlasses,
};

/// Grade de 1 toque do "Cadê minhas coisas?" (VIS02). Zera na virada do dia.
class ExitChecklistGrid extends ConsumerWidget {
  const ExitChecklistGrid({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = ref.watch(appLocalizationsProvider);
    final state = ref
        .watch(exitChecklistProvider)
        .forDay(ref.watch(lumenTodayProvider));
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;
    final muted = AppColors.mutedText(isDark);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth < 300 ? 2 : 3;
            final width = (constraints.maxWidth - 8 * (columns - 1)) / columns;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in ExitItem.values)
                  SizedBox(
                    width: width,
                    child: _ExitTile(
                      icon: exitItemIcon(item),
                      label: exitItemLabel(l10n, item),
                      checked: state.checked.contains(item),
                      accent: accent,
                      muted: muted,
                      isDark: isDark,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref.read(exitChecklistProvider.notifier).toggle(item);
                      },
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                state.allChecked
                    ? l10n.exitChecklistAllSet
                    : l10n.exitChecklistCount(
                        state.checked.length,
                        ExitItem.values.length,
                      ),
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ),
            if (state.checked.isNotEmpty)
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, kMinTapTarget),
                ),
                onPressed: () =>
                    ref.read(exitChecklistProvider.notifier).clear(),
                child: Text(l10n.exitChecklistClear),
              ),
          ],
        ),
        if (ref.watch(exitWidgetStatusProvider).valueOrNull?.isSupported ??
            false)
          TextButton.icon(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, kMinTapTarget),
              // Texto na mesma margem da contagem.
              padding: const EdgeInsets.only(right: 12),
            ),
            onPressed: () => ExitWidgetSheet.show(context),
            icon: const Icon(Icons.widgets_outlined, size: 18),
            label: Text(l10n.exitWidgetTitle),
          ),
      ],
    );
  }
}

class _ExitTile extends StatelessWidget {
  const _ExitTile({
    required this.icon,
    required this.label,
    required this.checked,
    required this.accent,
    required this.muted,
    required this.isDark,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool checked;
  final Color accent;
  final Color muted;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.input);
    return Semantics(
      button: true,
      checked: checked,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: checked
            ? accent.withValues(alpha: isDark ? 0.22 : 0.14)
            : (isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.black.withValues(alpha: 0.035)),
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    checked ? AppIcons.check : icon,
                    size: 24,
                    color: checked ? accent : muted,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: kMinBodySecondary,
                      fontWeight: checked ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
