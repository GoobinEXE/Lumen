import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/widgets/glass_toast.dart';
import 'app_update_providers.dart';

/// Aviso de versão nova no topo do Início. Só aparece no APK do site; some
/// sozinho quando não há o que avisar.
class AppUpdateBanner extends ConsumerWidget {
  const AppUpdateBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offer = ref.watch(appUpdateOfferProvider).valueOrNull;
    if (offer == null) return const SizedBox.shrink();

    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final release = offer.release;

    Future<void> open() async {
      HapticFeedback.lightImpact();
      final ok = await ref
          .read(appUpdateLauncherProvider)
          .open(release.pageUrl);
      if (!ok && context.mounted) {
        showGlassToast(context, l10n.appUpdateOpenFailed);
      }
    }

    Future<void> dismiss() async {
      HapticFeedback.selectionClick();
      await ref.read(appUpdateRepositoryProvider).dismiss(release.build);
      ref.invalidate(appUpdateOfferProvider);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.section),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: GlassSurface(
          padding: const EdgeInsets.all(AppSpacing.card),
          tint: AppColors.primary.withValues(alpha: isDark ? 0.16 : 0.10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(AppIcons.download, color: AppColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      offer.required
                          ? l10n.appUpdateRequiredTitle(release.version)
                          : l10n.appUpdateAvailableTitle(release.version),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                offer.required
                    ? l10n.appUpdateRequiredBody
                    : l10n.appUpdateAvailableBody,
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  if (!offer.required)
                    TextButton(
                      onPressed: dismiss,
                      child: Text(l10n.appUpdateLater),
                    ),
                  FilledButton(
                    onPressed: open,
                    child: Text(l10n.appUpdateDownload),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bloco "Atualizações" de Ajustes, só no APK do site: interruptor do aviso
/// e busca à mão.
class AppUpdateSettingsSection extends ConsumerStatefulWidget {
  const AppUpdateSettingsSection({
    super.key,
    required this.dividerColor,
    required this.tileBuilder,
  });

  final Color dividerColor;

  /// Monta a linha no mesmo padrão das outras de Ajustes.
  final Widget Function({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  })
  tileBuilder;

  @override
  ConsumerState<AppUpdateSettingsSection> createState() =>
      _AppUpdateSettingsSectionState();
}

class _AppUpdateSettingsSectionState
    extends ConsumerState<AppUpdateSettingsSection> {
  bool _checking = false;

  Future<void> _checkNow() async {
    if (_checking) return;
    final l10n = ref.read(appLocalizationsProvider);
    setState(() => _checking = true);
    HapticFeedback.selectionClick();
    final release = await ref
        .read(appUpdateRepositoryProvider)
        .latest(force: true);
    if (!mounted) return;
    setState(() => _checking = false);
    final installed = ref.read(installedBuildProvider);
    if (release == null) {
      showGlassToast(context, l10n.appUpdateCheckFailed);
    } else if (release.build <= installed) {
      showGlassToast(context, l10n.appUpdateUpToDate);
    } else {
      await ref.read(appUpdateRepositoryProvider).dismiss(0);
      ref.invalidate(appUpdateOfferProvider);
      final ok = await ref
          .read(appUpdateLauncherProvider)
          .open(release.pageUrl);
      if (!ok && mounted) showGlassToast(context, l10n.appUpdateOpenFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ref.watch(appLocalizationsProvider);
    final enabled = ref.watch(appUpdateEnabledProvider);

    void toggle(bool value) {
      HapticFeedback.selectionClick();
      ref.read(appUpdateEnabledProvider.notifier).set(value);
    }

    return GlassSurface(
      child: Column(
        children: [
          widget.tileBuilder(
            icon: AppIcons.download,
            title: l10n.appUpdateSettingTitle,
            subtitle: l10n.appUpdateSettingSubtitle,
            trailing: Switch.adaptive(
              applyCupertinoTheme: true,
              value: enabled,
              onChanged: toggle,
            ),
            onTap: () => toggle(!enabled),
          ),
          Divider(height: 1, color: widget.dividerColor),
          widget.tileBuilder(
            icon: AppIcons.refresh,
            title: l10n.appUpdateCheckNow,
            subtitle: _checking
                ? l10n.appUpdateChecking
                : l10n.appUpdateCheckNowSubtitle,
            onTap: _checking ? null : _checkNow,
          ),
        ],
      ),
    );
  }
}
