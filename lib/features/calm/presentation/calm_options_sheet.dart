import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/widgets/glass_choice_chip.dart';
import '../domain/calm_technique.dart';
import 'calm_about_sheet.dart';
import 'calm_copy.dart';
import 'calm_providers.dart';

/// Outras técnicas e as poucas escolhas do Acalmar agora. Devolve a técnica
/// tocada, que começa na hora.
class CalmOptionsSheet extends ConsumerWidget {
  const CalmOptionsSheet({super.key});

  static Future<CalmTechnique?> show(BuildContext context) =>
      showLumenSheet<CalmTechnique>(
        context: context,
        builder: (_) => const CalmOptionsSheet(),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final ink = calmInk(isDark);
    final muted = AppColors.mutedText(isDark);
    final settings = ref.watch(calmSettingsProvider);
    final notifier = ref.read(calmSettingsProvider.notifier);

    return GlassSheet(
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.calmOptions,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.calmOptionsHint,
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
            const SizedBox(height: 8),
            for (final technique in CalmTechnique.values)
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      button: true,
                      child: InkWell(
                        onTap: () => Navigator.pop(context, technique),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                technique.label(l10n),
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                technique.description(l10n),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Semantics(
                    selected: settings.first == technique,
                    child: IconButton(
                      constraints: const BoxConstraints(
                        minWidth: kMinTapTarget,
                        minHeight: kMinTapTarget,
                      ),
                      tooltip: '${l10n.calmPin}: ${technique.label(l10n)}',
                      icon: Icon(
                        settings.first == technique
                            ? Icons.push_pin_rounded
                            : Icons.push_pin_outlined,
                        size: 22,
                        color: settings.first == technique ? ink : muted,
                      ),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        notifier.change(settings.copyWith(first: technique));
                      },
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 16),
            Text(
              l10n.calmOptionsDuration,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: [
                for (final minutes in calmMinuteOptions)
                  GlassChoiceChip(
                    label: l10n.calmMinutes(minutes),
                    selected: settings.minutes == minutes,
                    selectedColor: calmColor,
                    checkColor: ink,
                    onTap: () =>
                        notifier.change(settings.copyWith(minutes: minutes)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.calmOptionsHaptic),
              value: settings.haptics,
              onChanged: (on) =>
                  notifier.change(settings.copyWith(haptics: on)),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.calmOptionsRecord),
              subtitle: Text(l10n.calmOptionsRecordHint),
              value: settings.record,
              onChanged: (on) => notifier.change(settings.copyWith(record: on)),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.calmAboutTitle),
              trailing: Icon(AppIcons.chevron, color: muted),
              onTap: () => CalmAboutSheet.show(context),
            ),
          ],
        ),
      ),
    );
  }
}
