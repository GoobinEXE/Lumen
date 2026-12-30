import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/glass_chip.dart';
import '../domain/neurodivergence.dart';
import 'profile_labels.dart';

/// Pergunta "Você tem alguma neurodivergência?" e, quando a resposta é sim
/// ou ainda não sei, a lista em múltipla escolha. Usada na primeira abertura
/// e na gaveta "Seu acompanhamento". O estado fica com quem chama.
class NeurodivergencePicker extends StatelessWidget {
  const NeurodivergencePicker({
    super.key,
    required this.l10n,
    required this.answer,
    required this.selected,
    required this.onAnswer,
    required this.onSelected,
    this.showHint = true,
  });

  final AppLocalizations l10n;
  final NeurodivergenceAnswer? answer;
  final Set<Neurodivergence> selected;
  final ValueChanged<NeurodivergenceAnswer> onAnswer;
  final ValueChanged<Set<Neurodivergence>> onSelected;
  final bool showHint;

  void _toggle(Neurodivergence value) {
    HapticFeedback.selectionClick();
    final next = {...selected};
    if (!next.remove(value)) next.add(value);
    onSelected({
      for (final v in Neurodivergence.values)
        if (next.contains(v)) v,
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = AppColors.mutedText(theme.brightness == Brightness.dark);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.profileNeurodivergenceLabel,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        if (showHint) ...[
          const SizedBox(height: 4),
          Text(
            l10n.profileNeurodivergenceHint,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in NeurodivergenceAnswer.values)
              GlassChip(
                label: neurodivergenceAnswerLabel(l10n, value),
                selected: answer == value,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onAnswer(value);
                },
              ),
          ],
        ),
        if (answer?.opensList == true) ...[
          const SizedBox(height: 16),
          Text(
            l10n.profileNeurodivergenceListLabel,
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in Neurodivergence.values)
                GlassChip(
                  label: neurodivergenceLabel(l10n, value),
                  selected: selected.contains(value),
                  onTap: () => _toggle(value),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
