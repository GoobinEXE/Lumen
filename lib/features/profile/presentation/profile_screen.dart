import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/widgets/async_placeholders.dart';
import '../../onboarding/domain/onboarding_profile_draft.dart';
import '../../onboarding/presentation/onboarding_profile_form.dart';
import '../data/user_profile_repository.dart';
import '../domain/user_profile.dart';
import 'profile_labels.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../../core/widgets/glass_app_bar.dart';
import '../../../core/widgets/glass_icon_button.dart';
import '../../../core/widgets/glass_nav_bar.dart';

/// Perfil e ajustes: o cartão de identidade e, abaixo, as seções de ajuste.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(appLocalizationsProvider);
    final profile = ref.watch(userProfileProvider);

    return GlassScaffold(
      appBar: GlassAppBar(
        title: Text(l10n.profileAndSettingsTitle),
        actions: [
          GlassIconButton(
            tooltip: l10n.profileEditButton,
            icon: AppIcons.edit,
            onPressed: () => _openEditSheet(context, profile),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            AppSpacing.screenV,
            AppSpacing.screenH,
            GlassNavBar.reservedBottom(context),
          ),
          children: [
            _ProfileHeaderCard(profile: profile),
            const SizedBox(height: AppSpacing.section),
            const SettingsSections(),
          ],
        ),
      ),
    );
  }
}

class _ProfileHeaderCard extends ConsumerWidget {
  const _ProfileHeaderCard({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = ref.watch(appLocalizationsProvider);
    final ink = isDark ? AppColors.textLight : AppColors.textDark;
    final muted = AppColors.mutedText(isDark);
    final displayName = profileDisplayName(profile, l10n.greetingName);

    final chips = <Widget>[];
    final age = profile.ageYears;
    if (age != null) {
      chips.add(_InfoChip(icon: AppIcons.person, label: l10n.profileAgeYears(age)));
    }
    final height = profile.heightCm;
    if (height != null) {
      chips.add(_InfoChip(
        icon: AppIcons.favoriteOutline,
        label: l10n.profileHeightChip(_metricText(height)),
      ));
    }
    final weight = profile.weightKg;
    if (weight != null) {
      chips.add(_InfoChip(
        icon: AppIcons.favoriteOutline,
        label: l10n.profileWeightChip(_metricText(weight)),
      ));
    }
    final sex = profile.biologicalSex;
    if (sex != null && sex.isNotEmpty) {
      chips.add(_InfoChip(
        icon: AppIcons.person,
        label: biologicalSexLabel(l10n, sex),
      ));
    }
    chips.add(_InfoChip(
      icon: AppIcons.chat,
      label: voiceToneLabel(l10n, profile.voiceToneProfile),
    ));

    final accent = isDark ? AppColors.primaryLight : AppColors.primary;
    final savedName = profile.trimmedName;

    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.card,
        AppSpacing.section,
        AppSpacing.card,
        AppSpacing.card,
      ),
      onTap: () => _openEditSheet(context, profile),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            ExcludeSemantics(
              child: Container(
                width: 72,
                height: 72,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withValues(alpha: 0.16),
                ),
                child: savedName == null
                    ? Icon(AppIcons.person, size: 32, color: accent)
                    : Text(
                        savedName.characters.first.toUpperCase(),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 12),
            Semantics(
              button: true,
              hint: l10n.profileEditButton,
              child: Text(
                displayName,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: ink,
                  letterSpacing: -0.4,
                ),
              ),
            ),
            if (profile.trimmedName == null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  l10n.profileNameEmpty,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: muted, fontSize: 13),
                ),
              ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: chips,
            ),
            if (profile.importedFromHealth) ...[
              const SizedBox(height: 14),
              _HealthBadge(l10n: l10n),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> _openEditSheet(BuildContext context, UserProfile profile) {
  return showLumenSheet<void>(
    context: context,
    builder: (ctx) => _ProfileEditSheet(profile: profile),
  );
}

String _metricText(double value) {
  final rounded = (value * 10).round() / 10;
  return rounded == rounded.roundToDouble()
      ? rounded.toInt().toString()
      : rounded.toString();
}

class _ProfileEditSheet extends ConsumerStatefulWidget {
  const _ProfileEditSheet({required this.profile});

  final UserProfile profile;

  @override
  ConsumerState<_ProfileEditSheet> createState() => _ProfileEditSheetState();
}

class _ProfileEditSheetState extends ConsumerState<_ProfileEditSheet> {
  late OnboardingProfileDraft _draft;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final profile = widget.profile;
    _draft = OnboardingProfileDraft(
      name: profile.trimmedName,
      birthDate: profile.birthDate,
      voiceToneProfile: profile.voiceToneProfile,
      heightCm: profile.heightCm,
      weightKg: profile.weightKg,
      biologicalSex: profile.biologicalSex,
    );
  }

  Future<void> _save() async {
    final d = _draft;
    if (_saving || d.hasInvalidMetrics) return;
    setState(() => _saving = true);
    HapticFeedback.lightImpact();
    final base = widget.profile;
    final next = base.copyWith(
      name: d.trimmedName,
      clearName: d.trimmedName == null,
      birthDate: d.birthDate,
      clearBirthDate: d.birthDate == null,
      heightCm: d.heightCm,
      clearHeightCm: d.heightCm == null,
      weightKg: d.weightKg,
      clearWeightKg: d.weightKg == null,
      biologicalSex: d.biologicalSex,
      clearBiologicalSex: d.biologicalSex == null || d.biologicalSex!.isEmpty,
      voiceToneProfile: d.voiceToneProfile ?? base.voiceToneProfile,
    );
    try {
      await ref.read(userProfileProvider.notifier).updateProfile(next);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);

    return GlassSheet(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.profileEditSheetTitle,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          OnboardingProfileForm(
            draft: _draft,
            l10n: l10n,
            onChanged: (next) => setState(() => _draft = next),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving || _draft.hasInvalidMetrics ? null : _save,
            child: BusyButtonChild(
              busy: _saving,
              label: Text(l10n.profileEditSave),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.textLight : AppColors.textDark;
    final muted = AppColors.mutedText(isDark);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.cardLight,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(
          color: isDark
              ? AppColors.cardBorderDark
              : AppColors.cardBorderLight,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: muted),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: ink,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _HealthBadge extends StatelessWidget {
  const _HealthBadge({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isDark ? AppColors.primaryLight : AppColors.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(AppIcons.favorite, size: 13, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            l10n.onboardingFromHealthTag,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
