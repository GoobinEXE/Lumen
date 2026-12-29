import 'package:flutter/material.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../domain/exit_widget.dart';
import 'exit_checklist_card.dart';

/// Quantos itens cabem no widget pequeno com alvo de toque confortável.
const exitWidgetSmallCapacity = 4;

/// Prévia dos três tamanhos do widget, na proporção da tela de início:
/// pequeno e médio à esquerda, grande à direita. Só mostra; não responde a
/// toque.
class ExitWidgetPreview extends StatelessWidget {
  const ExitWidgetPreview({
    super.key,
    required this.snapshot,
    required this.l10n,
  });

  final ExitWidgetSnapshot snapshot;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = _Colors(isDark);
    return Semantics(
      image: true,
      label: l10n.exitWidgetPreviewLabel,
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Sized(
                  size: const Size.square(158),
                  caption: l10n.exitWidgetSizeSmall,
                  colors: colors,
                  child: _Small(snapshot: snapshot, colors: colors),
                ),
                const SizedBox(height: 18),
                _Sized(
                  size: const Size(320, 158),
                  caption: l10n.exitWidgetSizeMedium,
                  colors: colors,
                  child: _Medium(snapshot: snapshot, colors: colors),
                ),
              ],
            ),
            const SizedBox(width: 24),
            _Sized(
              size: const Size(320, 336),
              caption: l10n.exitWidgetSizeLarge,
              colors: colors,
              child: _Large(snapshot: snapshot, colors: colors),
            ),
          ],
        ),
      ),
    );
  }
}

class _Colors {
  const _Colors(this.isDark);

  final bool isDark;

  Color get background => isDark ? AppColors.cardDark : AppColors.cardLight;
  Color get border =>
      isDark ? const Color(0x33FFFFFF) : AppColors.cardBorderLight;
  Color get text => isDark ? AppColors.textLight : AppColors.textDark;
  Color get muted => AppColors.mutedText(isDark);
  Color get accent => isDark ? AppColors.primaryLight : AppColors.success;
  Color get tile => isDark
      ? Colors.white.withValues(alpha: 0.07)
      : AppColors.surfaceContainerLight;
  Color get tileOn => isDark
      ? AppColors.primaryLight.withValues(alpha: 0.2)
      : AppColors.primary.withValues(alpha: 0.18);
}

class _Sized extends StatelessWidget {
  const _Sized({
    required this.size,
    required this.caption,
    required this.colors,
    required this.child,
  });

  final Size size;
  final String caption;
  final _Colors colors;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Miniatura: o texto do sistema grande não pode estourar o desenho.
    return MediaQuery.withNoTextScaling(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: size.width,
            height: size.height,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.background,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: colors.border, width: 2),
            ),
            child: child,
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 28,
            child: Text(
              caption,
              style: TextStyle(fontSize: 22, color: colors.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.entry,
    required this.colors,
    this.axis = Axis.vertical,
  });

  final ExitWidgetSnapshotItem entry;
  final _Colors colors;
  final Axis axis;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      entry.checked ? AppIcons.check : exitItemIcon(entry.item),
      size: 22,
      color: entry.checked ? colors.accent : colors.text,
    );
    // Como no widget: rótulo comprido encolhe em vez de cortar.
    final label = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        entry.label,
        maxLines: 1,
        style: TextStyle(
          fontSize: axis == Axis.vertical ? 11 : 13,
          fontWeight: FontWeight.w600,
          color: colors.text,
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: entry.checked ? colors.tileOn : colors.tile,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Flex(
        direction: axis,
        mainAxisAlignment: MainAxisAlignment.center,
        children: axis == Axis.vertical
            ? [icon, label]
            : [icon, const SizedBox(width: 6), Flexible(child: label)],
      ),
    );
  }
}

/// Grade que divide todo o espaço em linhas de até [columns] itens.
class _Grid extends StatelessWidget {
  const _Grid({
    required this.items,
    required this.columns,
    required this.builder,
  });

  final List<ExitWidgetSnapshotItem> items;
  final int columns;
  final Widget Function(ExitWidgetSnapshotItem item) builder;

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: 6,
      children: [
        for (var row = 0; row < items.length; row += columns)
          Expanded(
            child: Row(
              spacing: 6,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in items.skip(row).take(columns))
                  Expanded(child: builder(item)),
              ],
            ),
          ),
      ],
    );
  }
}

class _Small extends StatelessWidget {
  const _Small({required this.snapshot, required this.colors});

  final ExitWidgetSnapshot snapshot;
  final _Colors colors;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${snapshot.checkedCount}/${snapshot.items.length}',
          style: TextStyle(
            fontSize: 16,
            height: 1.1,
            fontWeight: FontWeight.w700,
            color: colors.text,
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: _Grid(
            items: snapshot.items.take(exitWidgetSmallCapacity).toList(),
            columns: 2,
            builder: (item) => _Tile(entry: item, colors: colors),
          ),
        ),
      ],
    );
  }
}

class _Medium extends StatelessWidget {
  const _Medium({required this.snapshot, required this.colors});

  final ExitWidgetSnapshot snapshot;
  final _Colors colors;

  @override
  Widget build(BuildContext context) {
    final items = snapshot.items;
    return Column(
      children: [
        _Header(snapshot: snapshot, colors: colors, fontSize: 15),
        const SizedBox(height: 8),
        Expanded(
          child: _Grid(
            items: items,
            columns: items.length == 4 ? 2 : 3,
            builder: (item) => _Tile(
              entry: item,
              colors: colors,
              axis: items.length <= 3 ? Axis.vertical : Axis.horizontal,
            ),
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.snapshot,
    required this.colors,
    required this.fontSize,
  });

  final ExitWidgetSnapshot snapshot;
  final _Colors colors;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: fontSize,
      height: 1.15,
      fontWeight: FontWeight.w700,
      color: colors.text,
    );
    return Row(
      children: [
        Expanded(
          child: Text(
            snapshot.headline,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        Text(
          '${snapshot.checkedCount}/${snapshot.items.length}',
          style: style.copyWith(color: colors.muted),
        ),
      ],
    );
  }
}

class _Large extends StatelessWidget {
  const _Large({required this.snapshot, required this.colors});

  final ExitWidgetSnapshot snapshot;
  final _Colors colors;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Header(snapshot: snapshot, colors: colors, fontSize: 17),
        const SizedBox(height: 8),
        Expanded(
          child: _Grid(
            items: snapshot.items,
            columns: 1,
            builder: (item) => _LargeRow(entry: item, colors: colors),
          ),
        ),
      ],
    );
  }
}

class _LargeRow extends StatelessWidget {
  const _LargeRow({required this.entry, required this.colors});

  final ExitWidgetSnapshotItem entry;
  final _Colors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: entry.checked ? colors.tileOn : colors.tile,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        spacing: 12,
        children: [
          Icon(exitItemIcon(entry.item), size: 22, color: colors.text),
          Expanded(
            child: Text(
              entry.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: colors.text,
              ),
            ),
          ),
          Icon(
            entry.checked ? Icons.check_circle_rounded : Icons.circle_outlined,
            size: 24,
            color: entry.checked ? colors.accent : colors.muted,
          ),
        ],
      ),
    );
  }
}
