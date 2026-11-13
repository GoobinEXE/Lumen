import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/widgets/glass_chip.dart';
import '../../../integrations/health/health_app_source.dart';
import '../../../integrations/health/health_source_preference.dart';
import '../data/health_sync_prefs.dart';

/// Nome da fonte de saúde, como aparece na tela.
String healthSourceLabel(AppLocalizations l10n, HealthAppSource source) {
  switch (source) {
    case HealthAppSource.samsungHealth:
      return l10n.healthSourceSamsung;
    case HealthAppSource.healthConnect:
      return l10n.healthSourceHealthConnect;
    case HealthAppSource.appleHealthKit:
      return l10n.healthSourceApple;
  }
}

String _preferenceLabel(AppLocalizations l10n, HealthSourcePreference value) {
  switch (value) {
    case HealthSourcePreference.automatic:
      return l10n.healthSourceAutomatic;
    case HealthSourcePreference.samsungHealth:
      return l10n.healthSourceSamsung;
    case HealthSourcePreference.healthConnect:
      return l10n.healthSourceHealthConnect;
  }
}

/// Por que o Samsung Health não conectou. Null quando conectou, quando ainda
/// não houve tentativa ou quando a pessoa escolheu o Health Connect.
String? samsungStatusHint(AppLocalizations l10n, String? status) {
  switch (status) {
    case null:
    case 'ready':
    case 'unknown':
      return null;
    case 'notAuthorized':
      return l10n.healthSourceSamsungNotAuthorized;
    case 'oldVersion':
      return l10n.healthSourceSamsungOldVersion;
    case 'notInitialized':
      return l10n.healthSourceSamsungNotInitialized;
    case 'disabled':
      return l10n.healthSourceSamsungDisabled;
    case 'unsupported':
      return l10n.healthSourceSamsungUnsupported;
    default:
      return l10n.healthSourceSamsungFailed;
  }
}

/// Estados em que abrir o Samsung Health resolve (atualizar, terminar a
/// configuração inicial, reativar).
bool samsungStatusOpensApp(String? status) =>
    status == 'oldVersion' ||
    status == 'notInitialized' ||
    status == 'disabled';

/// Escolha da fonte de saúde no Android, no padrão do card de Tema.
///
/// Só faz sentido com mais de uma fonte no aparelho: Ajustes mostra a seção
/// quando o Samsung Health está instalado.
class HealthSourceSection extends ConsumerStatefulWidget {
  const HealthSourceSection({super.key, required this.status});

  final HealthSourceStatus status;

  @override
  ConsumerState<HealthSourceSection> createState() =>
      _HealthSourceSectionState();
}

class _HealthSourceSectionState extends ConsumerState<HealthSourceSection> {
  bool _switching = false;

  Future<void> _choose(HealthSourcePreference value) async {
    if (_switching || ref.read(healthSourcePreferenceProvider) == value) {
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _switching = true);
    try {
      await ref.read(healthSourcePreferenceProvider.notifier).set(value);
      // Com a sincronização ligada, a fonte nova pede a própria permissão já;
      // sem isso o Samsung Health ficaria escolhido e sem nada para ler.
      if (ref.read(healthSyncEnabledProvider)) {
        await ref.read(healthServiceProvider).requestPermissions();
        ref.invalidate(sleepHistoryProvider);
        ref.invalidate(recoveryHistoryProvider);
        ref.invalidate(healthSourceStatusProvider);
      }
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final selected = ref.watch(healthSourcePreferenceProvider);
    final status = widget.status;
    final hint = selected == HealthSourcePreference.healthConnect
        ? null
        : samsungStatusHint(l10n, status.samsungStatus);

    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.settingsHealthSourceTitle,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.healthSourceSubtitle,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in HealthSourcePreference.values)
                GlassChip(
                  label: _preferenceLabel(l10n, value),
                  selected: selected == value,
                  onTap: _switching ? null : () => _choose(value),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Row(
              children: [
                if (_switching) ...[
                  const SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    _switching
                        ? l10n.healthSourceSwitching
                        : l10n.healthSourceActive(
                            healthSourceLabel(l10n, status.active),
                          ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (hint != null && !_switching) ...[
            const SizedBox(height: 6),
            Text(
              hint,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            if (samsungStatusOpensApp(status.samsungStatus))
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () =>
                      ref.read(healthServiceProvider).openSamsungHealth(),
                  child: Text(l10n.healthSourceOpenSamsung),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
