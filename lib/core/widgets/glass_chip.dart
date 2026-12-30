import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/lumen_glass_style.dart';

/// Pill de seleção — Liquid Glass no iOS; [FilterChip] Material 3 no Android.
class GlassChip extends StatelessWidget {
  const GlassChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.avatar,
    this.selectedColor,
    this.checkColor,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? avatar;
  final Color? selectedColor;

  /// Cor do check no tema claro, quando [selectedColor] é clara demais para
  /// um ícone. Sem ela, vale o acento.
  final Color? checkColor;

  /// Espaço do check (ícone 16 + respiro) no chip do iOS.
  static const double _checkSlot = 22;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = selectedColor ?? AppColors.primary;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    if (lumenUsesMaterialChrome()) {
      // M3 filter chip: desligado é contorno sobre a superfície; ligado é
      // preenchido na cor do acento, com check e borda, para a escolha se
      // ler de longe (o tom pastel antigo sumia ao lado do desligado).
      final scheme = theme.colorScheme;
      final ink = isDark ? AppColors.textLight : AppColors.textDark;
      final fill = Color.alphaBlend(
        accent.withValues(alpha: isDark ? 0.34 : 0.18),
        scheme.surface,
      );
      // O check fica num espaço fixo dentro do rótulo, e o peso da fonte não
      // muda: o chip mantém a largura e os vizinhos não andam no Wrap.
      final Widget lead = selected
          ? Icon(
              Icons.check_rounded,
              size: 18,
              color: isDark ? AppColors.textLight : checkColor ?? accent,
            )
          : (avatar ?? const SizedBox.shrink());
      final hasLead = selected || avatar != null;
      return FilterChip(
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasLead)
              SizedBox(width: _checkSlot, child: lead)
            else
              const SizedBox(width: _checkSlot / 2),
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: selected ? ink : scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (!hasLead) const SizedBox(width: _checkSlot / 2),
          ],
        ),
        selected: selected,
        showCheckmark: false,
        backgroundColor: scheme.surface,
        selectedColor: fill,
        // Borda com a mesma espessura nos dois estados (a espessura entra na
        // largura do chip); a escolha se lê pela cor, fundo e check.
        side: BorderSide(
          color: selected ? accent : scheme.outlineVariant,
          width: 1.5,
        ),
        onSelected: onTap == null
            ? null
            : (_) {
                if (!reduceMotion) HapticFeedback.selectionClick();
                onTap!();
              },
      );
    }

    // iOS: chip sólido (vidro só no chrome). Desligado tem contorno visível
    // sobre a gaveta branca; ligado tem fundo na cor do acento, borda, check
    // e texto em negrito, como no Android, para a escolha se ler de longe.
    final ink = isDark ? AppColors.textLight : AppColors.textDark;
    final textColor = selected ? ink : AppColors.mutedText(isDark);
    final fill = selected
        ? accent.withValues(alpha: isDark ? 0.32 : 0.16)
        : (isDark
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.black.withValues(alpha: 0.035));
    final borderColor = selected
        ? accent
        : (isDark
              ? Colors.white.withValues(alpha: 0.18)
              : Colors.black.withValues(alpha: 0.14));

    Widget pill = DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(AppRadii.chip),
        border: Border.all(color: borderColor, width: selected ? 1.6 : 1),
      ),
      // Mesma largura ligado e desligado: o check ocupa o espaço do respiro
      // lateral e o peso da fonte não muda. Assim os chips vizinhos não
      // andam no Wrap e um toque rápido não cai no chip errado.
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          selected || avatar != null ? 12 : 12 + _checkSlot / 2,
          8,
          selected || avatar != null ? 14 : 14 + _checkSlot / 2,
          8,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected)
              SizedBox(
                width: _checkSlot,
                child: Icon(
                  Icons.check_rounded,
                  size: 16,
                  color: isDark ? AppColors.textLight : checkColor ?? accent,
                ),
              )
            else if (avatar != null)
              SizedBox(width: _checkSlot, child: avatar),
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: textColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (onTap == null) return pill;

    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: () {
          if (!reduceMotion) {
            HapticFeedback.selectionClick();
          }
          onTap!();
        },
        behavior: HitTestBehavior.opaque,
        child: pill,
      ),
    );
  }
}

/// Ação em pill (equivalente a ActionChip).
class GlassActionChip extends StatelessWidget {
  const GlassActionChip({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    if (lumenUsesMaterialChrome()) {
      return ActionChip(
        label: Text(label),
        avatar: icon == null
            ? null
            : Icon(
                icon,
                size: 16,
                color: Theme.of(context).colorScheme.primary,
              ),
        onPressed: onTap,
      );
    }
    return GlassChip(
      label: label,
      onTap: onTap,
      avatar: icon == null
          ? null
          : Icon(icon, size: 16, color: Theme.of(context).colorScheme.primary),
    );
  }
}
