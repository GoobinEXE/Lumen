import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/widgets/glass_choice_chip.dart';
import '../domain/energy_filter.dart';
import 'energy_providers.dart';
import 'energy_style.dart';

Future<void> showEnergyFilterSheet(BuildContext context) =>
    showLumenSheet<void>(
      context: context,
      builder: (_) => const EnergyFilterSheet(),
    );

Future<void> showEnergyOrganizeSheet(BuildContext context) =>
    showLumenSheet<void>(
      context: context,
      builder: (_) => const EnergyOrganizeSheet(),
    );

class _SheetTitle extends StatelessWidget {
  const _SheetTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    ),
  );
}

/// Filtros da tela. Cada toque já vale; o botão só fecha a gaveta.
class EnergyFilterSheet extends ConsumerWidget {
  const EnergyFilterSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = ref.watch(appLocalizationsProvider);
    final filter = ref.watch(energyFilterProvider);
    void set(EnergyFilter next) =>
        ref.read(energyFilterProvider.notifier).state = next;

    Widget group(String title, List<Widget> chips, {String? hint}) => Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleSmall),
          if (hint != null) Text(hint, style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 6, children: chips),
        ],
      ),
    );

    List<Widget> either(bool? value, ValueChanged<bool?> onSelect) => [
      for (final (option, label) in [
        (null, l10n.energyFocusFilterAny),
        (true, l10n.energyFocusFilterWith),
        (false, l10n.energyFocusFilterWithout),
      ])
        GlassChoiceChip(
          label: label,
          selected: value == option,
          onTap: () => onSelect(option),
        ),
    ];

    return GlassSheet(
      footer: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.energyFocusApply),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _SheetTitle(l10n.energyFocusFilters)),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(kMinTapTarget, kMinTapTarget),
                  foregroundColor: theme.colorScheme.onSurface,
                ),
                onPressed: filter.activeCount == 0
                    ? null
                    : () => set(const EnergyFilter()),
                child: Text(l10n.energyFocusClear),
              ),
            ],
          ),
          group(l10n.energyFocusFilterSeries, [
            for (final series in EnergySeries.values)
              _ToggleChip(
                label: seriesLabel(l10n, series),
                selected: filter.shows(series),
                onTap: () => set(filter.toggleSeries(series)),
              ),
          ]),
          group(
            hint: l10n.energyFocusFilterPartHint,
            l10n.energyFocusFilterPart,
            [
              for (final part in DayPart.values)
                _ToggleChip(
                  label: dayPartLabel(l10n, part),
                  selected: filter.dayParts.contains(part),
                  onTap: () => set(filter.toggleDayPart(part)),
                ),
            ],
          ),
          group(
            l10n.sensoryOverloadChip,
            either(
              filter.sensoryOverload,
              (value) => set(filter.withSensoryOverload(value)),
            ),
          ),
          group(
            l10n.energyFocusFilterMedication,
            either(
              filter.tookMedication,
              (value) => set(filter.withTookMedication(value)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Chip de marcar e desmarcar, com o alvo de toque de 44.
class _ToggleChip extends StatelessWidget {
  const _ToggleChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    checked: selected,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: GlassChoiceChip(label: label, selected: selected, onTap: onTap),
  );
}

/// Mostrar, esconder e reordenar os blocos. Grava a cada mudança.
class EnergyOrganizeSheet extends ConsumerWidget {
  const EnergyOrganizeSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = ref.watch(appLocalizationsProvider);
    final view = ref.watch(energyViewProvider);
    final notifier = ref.read(energyViewProvider.notifier);

    return GlassSheet(
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SheetTitle(l10n.energyFocusOrganize),
            const SizedBox(height: 4),
            Text(
              l10n.energyFocusOrganizeHint,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              buildDefaultDragHandles: false,
              proxyDecorator: (child, _, _) => Material(
                color: isDark
                    ? AppColors.surfaceContainerHighDark
                    : AppColors.surfaceContainerLight,
                borderRadius: BorderRadius.circular(12),
                child: child,
              ),
              itemCount: view.order.length,
              onReorder: (from, to) => notifier.save(
                // O Flutter conta a posição com o item ainda no lugar antigo.
                view.move(view.order[from], to > from ? to - 1 : to),
              ),
              itemBuilder: (context, index) {
                final module = view.order[index];
                final label = moduleLabel(l10n, module);
                return Row(
                  key: ValueKey(module),
                  children: [
                    ReorderableDragStartListener(
                      index: index,
                      child: SizedBox.square(
                        dimension: kMinTapTarget,
                        child: Icon(
                          Icons.drag_handle_rounded,
                          color: AppColors.mutedText(isDark),
                        ),
                      ),
                    ),
                    Expanded(
                      child: MergeSemantics(
                        child: InkWell(
                          onTap: () => notifier.save(view.toggle(module)),
                          child: Row(
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  child: Text(
                                    label,
                                    style: theme.textTheme.bodyLarge,
                                  ),
                                ),
                              ),
                              Switch.adaptive(
                                value: view.isVisible(module),
                                onChanged: (_) =>
                                    notifier.save(view.toggle(module)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, kMinTapTarget),
                  foregroundColor: theme.colorScheme.onSurface,
                ),
                onPressed: view.hasDefaultModules
                    ? null
                    : () => notifier.save(view.resetModules()),
                child: Text(l10n.energyFocusOrganizeReset),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
