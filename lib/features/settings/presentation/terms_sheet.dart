import 'package:flutter/material.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';

/// Termos de uso numa gaveta, aberta a partir de Sobre.
Future<void> showTermsSheet(BuildContext context) {
  return showLumenSheet<void>(
    context: context,
    builder: (context) => const GlassSheet(child: TermsContent()),
  );
}

class TermsContent extends StatelessWidget {
  const TermsContent({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final ink = isDark ? AppColors.textLight : AppColors.textDark;
    final muted = AppColors.mutedText(isDark);

    final sections = <(String, String)>[
      (l10n.termsUseTitle, l10n.termsUseBody),
      (l10n.termsHealthTitle, l10n.termsHealthBody),
      (l10n.termsRemindersTitle, l10n.termsRemindersBody),
      (l10n.termsDataTitle, l10n.termsDataBody),
      (l10n.termsThirdPartyTitle, l10n.termsThirdPartyBody),
      (l10n.termsIpTitle, l10n.termsIpBody),
      (l10n.termsWarrantyTitle, l10n.termsWarrantyBody),
      (l10n.termsChangesTitle, l10n.termsChangesBody),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.aboutTermsTile,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.termsUpdated,
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
        for (final (title, body) in sections) ...[
          const SizedBox(height: AppSpacing.card),
          Semantics(
            header: true,
            child: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(body, style: theme.textTheme.bodyMedium?.copyWith(color: ink)),
        ],
      ],
    );
  }
}
