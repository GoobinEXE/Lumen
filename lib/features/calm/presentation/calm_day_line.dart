import 'package:flutter/material.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import 'calm_copy.dart';
import 'calm_screen.dart';

/// Entrada do Acalmar agora no Dia, abaixo do Primeiro passo.
class CalmDayLine extends StatelessWidget {
  const CalmDayLine({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final muted = AppColors.mutedText(isDark);
    return Semantics(
      button: true,
      label: l10n.calmTitle,
      hint: l10n.calmDayHint,
      excludeSemantics: true,
      onTap: () => openCalmScreen(context),
      child: GlassSurface(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.card,
          vertical: 12,
        ),
        onTap: () => openCalmScreen(context),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: calmColor.withValues(alpha: isDark ? 0.22 : 0.24),
                shape: BoxShape.circle,
              ),
              child: Icon(AppIcons.calm, size: 20, color: calmInk(isDark)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.calmTitle,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.calmDayHint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: muted,
                      fontSize: kMinBodySecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(AppIcons.chevron, size: 20, color: muted),
          ],
        ),
      ),
    );
  }
}
