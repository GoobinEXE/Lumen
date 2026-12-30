import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../../integrations/system/exit_widget_bridge.dart';
import '../domain/exit_checklist.dart';
import '../domain/exit_widget.dart';
import 'exit_checklist_card.dart';
import 'exit_widget_preview.dart';
import 'exit_widget_providers.dart';

/// Gaveta "Widget da tela de início": prévia dos tamanhos, itens e ordem, e
/// como adicionar neste aparelho. Cada mudança grava e o widget acompanha.
class ExitWidgetSheet extends ConsumerStatefulWidget {
  const ExitWidgetSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showLumenSheet<void>(
      context: context,
      builder: (context) => const ExitWidgetSheet(),
    );
  }

  @override
  ConsumerState<ExitWidgetSheet> createState() => _ExitWidgetSheetState();
}

class _ExitWidgetSheetState extends ConsumerState<ExitWidgetSheet> {
  bool _pinFailed = false;

  Future<void> _pin() async {
    final opened = await ref.read(exitWidgetBridgeProvider).requestPin();
    if (mounted) setState(() => _pinFailed = !opened);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = ref.watch(appLocalizationsProvider);
    final config = ref.watch(exitWidgetConfigProvider);
    final status =
        ref.watch(exitWidgetStatusProvider).valueOrNull ??
        const ExitWidgetStatus();
    final sectionStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
    );
    final onlyOne = config.visible.length == 1;

    return GlassSheet(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.exitWidgetTitle,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(l10n.exitWidgetSubtitle, style: theme.textTheme.bodySmall),
          const SizedBox(height: 16),
          Center(
            child: ExitWidgetPreview(
              snapshot: ref.watch(exitWidgetSnapshotProvider),
              l10n: l10n,
            ),
          ),
          const SizedBox(height: AppSpacing.section),
          Text(l10n.exitWidgetItemsTitle, style: sectionStyle),
          const SizedBox(height: 4),
          Text(
            onlyOne ? l10n.exitWidgetMinOne : l10n.exitWidgetItemsHint,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          _ItemList(config: config, l10n: l10n),
          const SizedBox(height: AppSpacing.section),
          Text(l10n.exitWidgetHowTitle, style: sectionStyle),
          const SizedBox(height: 8),
          if (status.canPin) ...[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _pin,
                icon: const Icon(AppIcons.add),
                label: Text(l10n.exitWidgetPin),
              ),
            ),
            if (_pinFailed)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    l10n.exitWidgetPinFailed,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
            const SizedBox(height: 12),
          ],
          ..._steps(l10n, status.platform, theme),
        ],
      ),
    );
  }

  List<Widget> _steps(
    AppLocalizations l10n,
    ExitWidgetPlatform platform,
    ThemeData theme,
  ) {
    final (steps, note) = switch (platform) {
      ExitWidgetPlatform.ios => (
        [
          l10n.exitWidgetHowIos1,
          l10n.exitWidgetHowIos2,
          l10n.exitWidgetHowIos3,
        ],
        l10n.exitWidgetHowIosResize,
      ),
      ExitWidgetPlatform.android => (
        [l10n.exitWidgetHowAndroid1, l10n.exitWidgetHowAndroid2],
        l10n.exitWidgetHowAndroidResize,
      ),
      ExitWidgetPlatform.none => (const <String>[], ''),
    };
    return [
      for (final (index, step) in steps.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${index + 1}. ',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Expanded(child: Text(step, style: theme.textTheme.bodyMedium)),
              ],
            ),
          ),
        ),
      if (note.isNotEmpty) Text(note, style: theme.textTheme.bodySmall),
    ];
  }
}

class _ItemList extends ConsumerWidget {
  const _ItemList({required this.config, required this.l10n});

  final ExitWidgetConfig config;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(exitWidgetConfigProvider.notifier);
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      buildDefaultDragHandles: false,
      itemCount: config.order.length,
      onReorderStart: (_) => HapticFeedback.selectionClick(),
      // `to` conta a posição antes de o item sair da lista.
      onReorder: (from, to) => notifier.move(from, to > from ? to - 1 : to),
      proxyDecorator: (child, _, _) => Material(
        elevation: 3,
        color: Theme.of(context).brightness == Brightness.dark
            ? AppColors.surfaceContainerHighestDark
            : AppColors.cardLight,
        borderRadius: BorderRadius.circular(AppRadii.input),
        child: child,
      ),
      itemBuilder: (context, index) {
        final item = config.order[index];
        return _ItemRow(
          key: ValueKey(item),
          index: index,
          item: item,
          label: exitItemLabel(l10n, item),
          reorderLabel: l10n.exitWidgetReorder(exitItemLabel(l10n, item)),
          visible: config.isVisible(item),
          onChanged: config.isVisible(item) && !config.canHide(item)
              ? null
              : (value) {
                  HapticFeedback.selectionClick();
                  notifier.setVisible(item, value);
                },
        );
      },
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    super.key,
    required this.index,
    required this.item,
    required this.label,
    required this.reorderLabel,
    required this.visible,
    required this.onChanged,
  });

  final int index;
  final ExitItem item;
  final String label;
  final String reorderLabel;
  final bool visible;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = AppColors.mutedText(theme.brightness == Brightness.dark);
    final change = onChanged;
    return Material(
      type: MaterialType.transparency,
      child: Row(
        children: [
          Expanded(
            child: MergeSemantics(
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadii.input),
                onTap: change == null ? null : () => change(!visible),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 52),
                  child: Row(
                    children: [
                      Icon(exitItemIcon(item), size: 22, color: muted),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(label, style: theme.textTheme.bodyLarge),
                      ),
                      Switch.adaptive(value: visible, onChanged: change),
                    ],
                  ),
                ),
              ),
            ),
          ),
          ReorderableDragStartListener(
            index: index,
            child: Semantics(
              label: reorderLabel,
              child: SizedBox.square(
                dimension: kMinTapTarget,
                child: Icon(Icons.drag_handle_rounded, color: muted),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
