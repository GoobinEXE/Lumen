import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/widgets/glass_toast.dart';
import '../../../integrations/system/system_settings.dart';
import '../../settings/presentation/settings_screen.dart';
import '../data/user_profile_repository.dart';
import '../service/profile_photo_service.dart';

final profilePhotoServiceProvider = Provider<ProfilePhotoService>((ref) {
  return ProfilePhotoService();
});

/// Arquivo da foto do perfil, ou null sem foto (ou se o arquivo sumiu).
final profilePhotoFileProvider = FutureProvider<File?>((ref) {
  final name = ref.watch(userProfileProvider.select((p) => p.photoFileName));
  return ref.watch(profilePhotoServiceProvider).resolve(name);
});

/// Chave do aviso antes da câmera: aparece só na primeira vez.
const String cameraIntroSeenKey = 'noa_camera_intro_seen_v1';

/// Círculo com a foto do perfil, a inicial do nome ou o ícone de pessoa.
class ProfilePhotoCircle extends ConsumerWidget {
  const ProfilePhotoCircle({
    super.key,
    required this.size,
    this.name,
    this.textStyle,
  });

  final double size;
  final String? name;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;
    final file = ref.watch(profilePhotoFileProvider).valueOrNull;
    final initial = name == null || name!.isEmpty
        ? null
        : name!.characters.first.toUpperCase();

    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primary.withValues(alpha: 0.16),
      ),
      child: initial == null
          ? Icon(AppIcons.person, size: size * 0.44, color: accent)
          : Text(
              initial,
              style: (textStyle ?? Theme.of(context).textTheme.headlineMedium)
                  ?.copyWith(color: accent, fontWeight: FontWeight.w700),
            ),
    );

    if (file == null) return fallback;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return ClipOval(
      child: Image.file(
        file,
        // Chave pelo caminho: foto nova troca a imagem na hora.
        key: ValueKey(file.path),
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * dpr).round(),
        gaplessPlayback: true,
        // Arquivo corrompido ou ilegível volta para a inicial.
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

/// Abre a gaveta de foto: galeria, câmera e remover.
Future<void> openProfilePhotoSheet(BuildContext context, WidgetRef ref) {
  return showLumenSheet<void>(
    context: context,
    builder: (_) => const _PhotoSourceSheet(),
  );
}

class _PhotoSourceSheet extends ConsumerWidget {
  const _PhotoSourceSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final hasPhoto = ref.watch(profilePhotoFileProvider).valueOrNull != null;
    final name = ref.watch(userProfileProvider).trimmedName;

    return GlassSheet(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: ProfilePhotoCircle(size: 88, name: name)),
          const SizedBox(height: 14),
          Text(
            l10n.profilePhotoTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.profilePhotoSubtitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: AppSpacing.section),
          GlassSurface(
            child: Column(
              children: [
                _OptionTile(
                  icon: AppIcons.photoLibrary,
                  label: l10n.profilePhotoGallery,
                  onTap: () =>
                      _choose(context, ref, ProfilePhotoSource.gallery),
                ),
                Divider(height: 1, color: AppColors.glassBorder(isDark)),
                _OptionTile(
                  icon: AppIcons.camera,
                  label: l10n.profilePhotoCamera,
                  onTap: () => _choose(context, ref, ProfilePhotoSource.camera),
                ),
                if (hasPhoto) ...[
                  Divider(height: 1, color: AppColors.glassBorder(isDark)),
                  _OptionTile(
                    icon: AppIcons.delete,
                    label: l10n.profilePhotoRemove,
                    destructive: true,
                    onTap: () => _remove(context, ref),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _choose(
    BuildContext context,
    WidgetRef ref,
    ProfilePhotoSource source,
  ) async {
    HapticFeedback.selectionClick();
    // A gaveta fecha antes do seletor do sistema abrir; daqui em diante usa o
    // container do app, não o ref da gaveta (que deixa de existir).
    final container = ProviderScope.containerOf(context, listen: false);
    final l10n = container.read(appLocalizationsProvider);
    final navigator = Navigator.of(context);
    final rootContext = navigator.context;

    if (source == ProfilePhotoSource.camera) {
      final prefs = container.read(sharedPreferencesProvider);
      if (!(prefs.getBool(cameraIntroSeenKey) ?? false)) {
        final go = await _showNotice(
          context,
          icon: AppIcons.camera,
          title: l10n.profilePhotoCameraIntroTitle,
          body: l10n.profilePhotoCameraIntroBody,
          primary: l10n.profilePhotoCameraIntroContinue,
          secondary: l10n.profilePhotoNotNow,
        );
        if (go != true) return;
        await prefs.setBool(cameraIntroSeenKey, true);
      }
    }

    navigator.pop();
    await savePickedProfilePhoto(
      container,
      source,
      onFailure: (failure) async {
        if (!rootContext.mounted) return;
        switch (failure) {
          case ProfilePhotoFailure.accessDenied:
            final open = await _showNotice(
              rootContext,
              icon: source == ProfilePhotoSource.camera
                  ? AppIcons.camera
                  : AppIcons.photoLibrary,
              title: source == ProfilePhotoSource.camera
                  ? l10n.profilePhotoCameraDeniedTitle
                  : l10n.profilePhotoLibraryDeniedTitle,
              body: l10n.profilePhotoDeniedBody,
              primary: l10n.profilePhotoOpenSettings,
              secondary: l10n.profilePhotoNotNow,
            );
            if (open == true) {
              await container
                  .read(systemSettingsProvider)
                  .open(SystemSettingsTarget.app);
            }
          case ProfilePhotoFailure.noCamera:
            showGlassToast(rootContext, l10n.profilePhotoNoCamera);
          case ProfilePhotoFailure.failed:
            showGlassToast(rootContext, l10n.profilePhotoFailed);
        }
      },
    );
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    HapticFeedback.selectionClick();
    final container = ProviderScope.containerOf(context, listen: false);
    Navigator.of(context).pop();
    await removeProfilePhoto(container);
  }
}

/// Escolhe, guarda e liga a foto ao perfil. Usa o container do app, para
/// funcionar depois que a gaveta que pediu a foto já fechou.
Future<void> savePickedProfilePhoto(
  ProviderContainer container,
  ProfilePhotoSource source, {
  required Future<void> Function(ProfilePhotoFailure failure) onFailure,
}) async {
  final previous = container.read(userProfileProvider).photoFileName;
  final result = await container
      .read(profilePhotoServiceProvider)
      .pickAndStore(source, previousFileName: previous);
  if (result.isSaved) {
    final notifier = container.read(userProfileProvider.notifier);
    await notifier.updateProfile(
      container
          .read(userProfileProvider)
          .copyWith(photoFileName: result.fileName),
    );
    container.invalidate(profilePhotoFileProvider);
    HapticFeedback.lightImpact();
    return;
  }
  if (result.isCancelled) return;
  await onFailure(result.failure!);
}

/// Na abertura do app: aplica a foto que o Android devolveu depois de fechar
/// o Lumen durante a câmera (memória baixa). Sem nada pendente, não faz nada.
Future<void> recoverLostProfilePhoto(ProviderContainer container) async {
  final previous = container.read(userProfileProvider).photoFileName;
  final result = await container
      .read(profilePhotoServiceProvider)
      .recoverLost(previousFileName: previous);
  if (result == null || !result.isSaved) return;
  await container
      .read(userProfileProvider.notifier)
      .updateProfile(
        container
            .read(userProfileProvider)
            .copyWith(photoFileName: result.fileName),
      );
  container.invalidate(profilePhotoFileProvider);
}

/// Apaga a foto e tira do perfil.
Future<void> removeProfilePhoto(ProviderContainer container) async {
  final profile = container.read(userProfileProvider);
  await container
      .read(profilePhotoServiceProvider)
      .remove(profile.photoFileName);
  await container
      .read(userProfileProvider.notifier)
      .updateProfile(profile.copyWith(clearPhoto: true));
  container.invalidate(profilePhotoFileProvider);
}

/// Aviso no estilo do app (gaveta sólida, ícone, título, texto e dois botões).
Future<bool?> _showNotice(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String body,
  required String primary,
  required String secondary,
}) {
  return showLumenSheet<bool>(
    context: context,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final isDark = theme.brightness == Brightness.dark;
      final accent = isDark ? AppColors.primaryLight : AppColors.primary;
      return GlassSheet(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withValues(alpha: 0.16),
                ),
                child: Icon(icon, size: 30, color: accent),
              ),
            ),
            const SizedBox(height: 14),
            Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.mutedText(isDark),
              ),
            ),
            const SizedBox(height: AppSpacing.section),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(primary),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(secondary),
            ),
          ],
        ),
      );
    },
  );
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final color = destructive
        ? theme.colorScheme.error
        : (isDark ? AppColors.textLight : AppColors.textDark);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        overlayColor: glassInkOverlay,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Icon(
                icon,
                size: 22,
                color: destructive ? color : AppColors.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
