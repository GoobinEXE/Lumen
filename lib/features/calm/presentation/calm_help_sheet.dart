import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/theme/glass_surface.dart';
import '../service/calm_launcher.dart';
import 'calm_providers.dart';
import 'widgets/calm_stage.dart';

/// Preciso de ajuda: quando ligar para a emergência e os botões de ligar. Os
/// números são do Brasil, e o aviso vem antes deles em todo idioma.
class CalmHelpSheet extends ConsumerStatefulWidget {
  const CalmHelpSheet({super.key});

  static Future<void> show(BuildContext context) => showLumenSheet<void>(
    context: context,
    builder: (_) => const CalmHelpSheet(),
  );

  @override
  ConsumerState<CalmHelpSheet> createState() => _CalmHelpSheetState();
}

class _CalmHelpSheetState extends ConsumerState<CalmHelpSheet> {
  String? _failed;

  Future<void> _call(String number) async {
    setState(() => _failed = null);
    final ok = await ref.read(calmLauncherProvider).call(number);
    if (mounted && !ok) setState(() => _failed = number);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final body = theme.textTheme.bodyLarge?.copyWith(height: 1.4);
    final strong = body?.copyWith(fontWeight: FontWeight.w600);
    final failed = _failed;

    final compact = CalmStage.isCompact(context);
    final buttons = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (failed != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(l10n.calmCallFailed(failed), style: strong),
            ),
          ),
        ElevatedButton.icon(
          onPressed: () => _call(CalmLauncher.samu),
          icon: const Icon(Icons.phone_rounded),
          label: Text(l10n.calmCallSamu, textAlign: TextAlign.center),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _call(CalmLauncher.cvv),
          icon: const Icon(Icons.phone_outlined),
          label: Text(l10n.calmCallCvv, textAlign: TextAlign.center),
        ),
      ],
    );

    return GlassSheet(
      // Ligar fica à vista. Com pouca altura para o texto, os botões vêm antes
      // dos sinais em vez de cobri-los.
      footer: compact ? null : buttons,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.calmHelp,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (compact) ...[buttons, const SizedBox(height: 16)],
          Text(l10n.calmHelpEmergencyTitle, style: strong),
          const SizedBox(height: 8),
          for (final sign in [
            l10n.calmHelpSignChest,
            l10n.calmHelpSignBreath,
            l10n.calmHelpSignFaint,
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: MergeSemantics(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(child: Text('•  ', style: body)),
                    Expanded(child: Text(sign, style: body)),
                  ],
                ),
              ),
            ),
          Text(l10n.calmHelpFirstTime, style: strong),
          const SizedBox(height: 12),
          Text(l10n.calmHelpCvv, style: body),
          const SizedBox(height: 12),
          Text(l10n.calmHelpOutside, style: strong),
        ],
      ),
    );
  }
}
