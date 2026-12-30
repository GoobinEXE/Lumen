import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/widgets/glass_chip.dart';
import '../../../core/widgets/glass_toast.dart';
import '../../../integrations/health/health_app_source.dart';
import '../../../integrations/health/health_source_preference.dart';
import '../../settings/domain/app_version.dart';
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
    case 'timeout':
      return l10n.healthSourceSamsungTimeout;
    case 'notInstalled':
      return l10n.healthSourceSamsungNotFound;
    default:
      return l10n.healthSourceSamsungFailed;
  }
}

/// Estados em que abrir o Samsung Health resolve (atualizar, terminar a
/// configuração inicial, reativar).
bool samsungStatusOpensApp(String? status) =>
    status == 'oldVersion' ||
    status == 'notInitialized' ||
    status == 'disabled' ||
    status == 'timeout';

/// Estados em que vale tentar o Samsung Health de novo: tudo que não é
/// sucesso nem limite do aparelho.
bool samsungStatusCanRetry(String? status) =>
    status != null &&
    status != 'ready' &&
    status != 'unknown' &&
    status != 'unsupported';

/// Texto técnico para a pessoa copiar e mandar quando o Samsung Health não
/// conecta. Fica em inglês técnico de propósito: é para quem vai depurar.
String samsungDiagnosticsText({
  required Map<String, Object?> diagnostics,
  required HealthSourcePreference preference,
  required HealthSourceStatus status,
}) {
  final lines = <String>[
    'Lumen ${AppVersion.name} (${AppVersion.build})',
    'source.preference: ${preference.name}',
    'source.active: ${status.active.name}',
    'samsung.visible: ${status.samsungInstalled}',
    'samsung.status: ${status.samsungStatus ?? '-'}',
    for (final entry in diagnostics.entries)
      'device.${entry.key}: ${entry.value ?? '-'}',
  ];
  return lines.join('\n');
}

/// Escolha da fonte de saúde no Android, no padrão do card de Tema.
///
/// Aparece em todo Android: o Samsung Health instalado por fora da loja
/// pode não aparecer para o sistema, e a pessoa ainda precisa poder
/// escolhê-lo. Escolhido, o Lumen tenta o SDK mesmo sem achar o pacote.
class HealthSourceSection extends ConsumerStatefulWidget {
  const HealthSourceSection({super.key, required this.status});

  final HealthSourceStatus status;

  @override
  ConsumerState<HealthSourceSection> createState() =>
      _HealthSourceSectionState();
}

class _HealthSourceSectionState extends ConsumerState<HealthSourceSection>
    with WidgetsBindingObserver {
  bool _switching = false;
  bool _retrying = false;

  /// A pessoa abriu o Samsung Health por aqui: na volta ao Lumen, tenta de
  /// novo sem pedir outro toque.
  bool _retryOnResume = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_retryOnResume) return;
    _retryOnResume = false;
    _retry();
  }

  void _invalidateHealth() {
    ref.invalidate(sleepHistoryProvider);
    ref.invalidate(recoveryHistoryProvider);
    ref.invalidate(healthSourceStatusProvider);
  }

  Future<void> _retry() async {
    if (_retrying || _switching) return;
    setState(() => _retrying = true);
    try {
      await ref.read(healthServiceProvider).retrySource();
      _invalidateHealth();
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  Future<void> _openSamsung() async {
    final opened = await ref.read(healthServiceProvider).openSamsungHealth();
    if (opened) _retryOnResume = true;
  }

  Future<void> _copyDiagnostics(AppLocalizations l10n) async {
    HapticFeedback.selectionClick();
    final diagnostics = await ref
        .read(healthServiceProvider)
        .sourceDiagnostics();
    final text = samsungDiagnosticsText(
      diagnostics: diagnostics,
      preference: ref.read(healthSourcePreferenceProvider),
      status: widget.status,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) showGlassToast(context, l10n.healthSourceDiagnosticsCopied);
  }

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
        _invalidateHealth();
      } else {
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
    final wantsSamsung = selected != HealthSourcePreference.healthConnect;
    final hint = wantsSamsung
        ? samsungStatusHint(l10n, status.samsungStatus)
        : null;
    // Automático só tenta o Samsung Health quando o sistema mostra o app;
    // instalado por fora da loja, a saída é escolhê-lo à mão.
    final hiddenHint =
        selected == HealthSourcePreference.automatic && !status.samsungInstalled
        ? l10n.healthSourceSamsungHidden
        : null;
    final busy = _switching || _retrying;
    final canRetry =
        wantsSamsung &&
        status.active != HealthAppSource.samsungHealth &&
        samsungStatusCanRetry(status.samsungStatus);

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
                  onTap: busy ? null : () => _choose(value),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Row(
              children: [
                if (busy) ...[
                  const SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    _retrying
                        ? l10n.healthSourceRetrying
                        : _switching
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
          if (hiddenHint != null && !busy) ...[
            const SizedBox(height: 6),
            Text(
              hiddenHint,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ],
          if (hint != null && !busy) ...[
            const SizedBox(height: 6),
            Text(
              hint,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            Wrap(
              spacing: 4,
              children: [
                if (canRetry)
                  TextButton(
                    onPressed: _retry,
                    child: Text(l10n.healthSourceRetry),
                  ),
                if (samsungStatusOpensApp(status.samsungStatus))
                  TextButton(
                    onPressed: _openSamsung,
                    child: Text(l10n.healthSourceOpenSamsung),
                  ),
                if (canRetry)
                  TextButton(
                    onPressed: () => _copyDiagnostics(l10n),
                    child: Text(l10n.healthSourceCopyDiagnostics),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
