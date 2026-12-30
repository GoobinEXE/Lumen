import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/widgets/glass_app_bar.dart';
import '../../../core/widgets/glass_toast.dart';
import '../../../core/widgets/prism_signature.dart';
import '../domain/app_version.dart';
import 'settings_screen.dart';
import 'terms_sheet.dart';

/// Abre a tela Sobre na mesma pilha dos Ajustes.
void openAboutScreen(BuildContext context) {
  Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const AboutScreen()));
}

/// Sobre: versão, o que o app é e não é, dados, termos, licenças e marcas.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(appLocalizationsProvider);
    return GlassScaffold(
      appBar: GlassAppBar(title: Text(l10n.aboutScreenTitle)),
      body: const AboutSections(),
    );
  }
}

/// Corpo da tela Sobre, separado para os testes montarem sem o chrome.
class AboutSections extends ConsumerWidget {
  const AboutSections({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final ink = isDark ? AppColors.textLight : AppColors.textDark;
    final bodyStyle = theme.textTheme.bodyMedium?.copyWith(color: ink);
    final version = l10n.aboutVersion(AppVersion.name, AppVersion.build);

    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        AppSpacing.card,
        AppSpacing.screenH,
        AppSpacing.section + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        GlassSurface(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.section),
            child: Column(
              children: [
                Text(
                  'Lumen',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 4),
                Semantics(
                  button: true,
                  hint: l10n.aboutVersionCopyHint,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadii.input),
                    overlayColor: glassInkOverlay,
                    onTap: () => _copyVersion(context, l10n, version),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            version,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: muted,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(AppIcons.copy, size: 14, color: muted),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.card),
                Text(
                  l10n.aboutTagline,
                  textAlign: TextAlign.center,
                  style: bodyStyle,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.section),
        _TextCard(
          icon: AppIcons.spa,
          title: l10n.aboutWhatTitle,
          children: [Text(l10n.aboutWhatBody, style: bodyStyle)],
        ),
        const SizedBox(height: AppSpacing.card),
        _TextCard(
          icon: AppIcons.health,
          title: l10n.aboutMedicalTitle,
          children: [
            Text(l10n.aboutMedicalBody, style: bodyStyle),
            const SizedBox(height: 8),
            Text(
              l10n.aboutCrisisBody,
              style: bodyStyle?.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.card),
        _TextCard(
          icon: AppIcons.lock,
          title: l10n.aboutDataTitle,
          children: [Text(l10n.aboutDataBody, style: bodyStyle)],
        ),
        const SizedBox(height: AppSpacing.section),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(
            l10n.aboutLegalTitle,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: muted,
            ),
          ),
        ),
        GlassSurface(
          child: Column(
            children: [
              _LinkTile(
                icon: AppIcons.edit,
                title: l10n.aboutTermsTile,
                subtitle: l10n.aboutTermsSubtitle,
                onTap: () {
                  HapticFeedback.selectionClick();
                  showTermsSheet(context);
                },
              ),
              Divider(height: 1, color: AppColors.glassBorder(isDark)),
              _LinkTile(
                icon: AppIcons.lock,
                title: l10n.settingsPrivacyTitle,
                subtitle: l10n.settingsPrivacySubtitle,
                onTap: () => _openPrivacy(context, ref, l10n),
              ),
              Divider(height: 1, color: AppColors.glassBorder(isDark)),
              _LinkTile(
                icon: AppIcons.tasks,
                title: l10n.aboutLicensesTile,
                subtitle: l10n.aboutLicensesSubtitle,
                onTap: () {
                  HapticFeedback.selectionClick();
                  openLicensesPage(
                    context,
                    version: version,
                    legalese: _copyright(l10n),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.section),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            l10n.aboutTrademarks,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ),
        const SizedBox(height: AppSpacing.section),
        Text(
          _copyright(l10n),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
        const SizedBox(height: AppSpacing.card),
        const Center(child: PrismSignature()),
      ],
    );
  }

  String _copyright(AppLocalizations l10n) {
    final now = DateTime.now().year;
    const since = AppVersion.copyrightSince;
    final years = now > since ? '$since–$now' : '$since';
    return l10n.aboutCopyright(years);
  }

  void _copyVersion(
    BuildContext context,
    AppLocalizations l10n,
    String version,
  ) {
    HapticFeedback.selectionClick();
    Clipboard.setData(ClipboardData(text: 'Lumen $version'));
    showGlassToast(context, l10n.aboutVersionCopied);
  }

  Future<void> _openPrivacy(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) async {
    HapticFeedback.selectionClick();
    final ok = await ref.read(privacyPolicyLauncherProvider).open();
    if (!context.mounted || ok) return;
    showGlassToast(context, l10n.settingsPrivacyOpenFailed);
  }
}

/// Licenças do Flutter com a barra de status legível.
///
/// O `AppBar` da página do Flutter deduz o contraste da barra de status pela
/// cor de fundo; no iOS o tema do app deixa o fundo transparente e ele erra
/// (relógio branco sobre fundo claro). Aqui o fundo e o contraste vêm do tema.
void openLicensesPage(
  BuildContext context, {
  required String version,
  required String legalese,
}) {
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;
  final background = theme.scaffoldBackgroundColor.a == 0
      ? (isDark ? AppColors.backgroundDark : AppColors.backgroundLight)
      : theme.scaffoldBackgroundColor;
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => Theme(
        data: theme.copyWith(
          scaffoldBackgroundColor: background,
          appBarTheme: theme.appBarTheme.copyWith(
            backgroundColor: background,
            foregroundColor: isDark ? AppColors.textLight : AppColors.textDark,
            systemOverlayStyle: isDark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,
          ),
        ),
        child: LicensePage(
          applicationName: 'Lumen',
          applicationVersion: version,
          applicationLegalese: legalese,
        ),
      ),
    ),
  );
}

class _TextCard extends StatelessWidget {
  const _TextCard({
    required this.icon,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final ink = isDark ? AppColors.textLight : AppColors.textDark;
    return GlassSurface(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: AppColors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _LinkTile extends StatelessWidget {
  const _LinkTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final ink = isDark ? AppColors.textLight : AppColors.textDark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        overlayColor: glassInkOverlay,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 22, color: AppColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(AppIcons.forward, size: 16, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}
