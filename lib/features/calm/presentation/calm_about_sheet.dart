import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../domain/calm_technique.dart';
import 'calm_copy.dart';
import 'calm_providers.dart';

/// Sobre as técnicas: o que cada uma tem de evidência, os limites e as fontes.
class CalmAboutSheet extends ConsumerStatefulWidget {
  const CalmAboutSheet({super.key});

  static Future<void> show(BuildContext context) => showLumenSheet<void>(
    context: context,
    builder: (_) => const CalmAboutSheet(),
  );

  @override
  ConsumerState<CalmAboutSheet> createState() => _CalmAboutSheetState();
}

class _CalmAboutSheetState extends ConsumerState<CalmAboutSheet> {
  /// Página que não abriu: o aviso fica embaixo dela, porque um toast sairia
  /// atrás da gaveta.
  String? _failed;

  Future<void> _open(String url) async {
    final ok = await ref.read(calmLauncherProvider).openPage(Uri.parse(url));
    if (mounted) setState(() => _failed = ok ? null : url);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final body = theme.textTheme.bodyMedium?.copyWith(
      color: theme.textTheme.bodyLarge?.color,
      height: 1.45,
    );
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 4),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );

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
                l10n.calmAboutTitle,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(l10n.calmAboutScope, style: body),
            const SizedBox(height: 8),
            Text(l10n.calmAboutPanic, style: body),
            const SizedBox(height: 8),
            Text(l10n.calmDizzy, style: body),
            for (final technique in CalmTechnique.values) ...[
              heading(technique.label(l10n)),
              Text(technique.about(l10n), style: body),
            ],
            heading(l10n.calmAboutSources),
            for (final (title, url) in calmSources) ...[
              Semantics(
                link: true,
                child: InkWell(
                  onTap: () => _open(url),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: kMinTapTarget,
                      minWidth: double.infinity,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      heightFactor: 1,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          title,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: calmInk(isDark),
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (_failed == url)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    l10n.calmOpenFailed,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.mutedText(isDark),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
