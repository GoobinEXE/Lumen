import 'package:noa/l10n/app_localizations.dart';

import '../domain/unstuck_context.dart';
import '../domain/unstuck_own_steps.dart';

/// Um passo pronto para a tela.
typedef UnstuckStepCopy = ({String title, String instruction, String action});

extension UnstuckContextLabels on UnstuckContext {
  String label(AppLocalizations l10n) => switch (this) {
    UnstuckContext.starting => l10n.unstuckContextStarting,
    UnstuckContext.scattered => l10n.unstuckContextScattered,
    UnstuckContext.overload => l10n.unstuckContextOverload,
    UnstuckContext.drained => l10n.unstuckContextDrained,
  };
}

/// Os três passos do Lumen para [context].
List<UnstuckStepCopy> lumenUnstuckSteps(
  AppLocalizations l10n,
  UnstuckContext context,
) => switch (context) {
  UnstuckContext.starting => [
    (
      title: l10n.unstuckStep1Title,
      instruction: l10n.unstuckStep1Instruction,
      action: l10n.unstuckStep1Action,
    ),
    (
      title: l10n.unstuckStep2Title,
      instruction: l10n.unstuckStep2Instruction,
      action: l10n.unstuckStep2Action,
    ),
    (
      title: l10n.unstuckStep3Title,
      instruction: l10n.unstuckStep3Instruction,
      action: l10n.unstuckStep3Action,
    ),
  ],
  UnstuckContext.scattered => [
    (
      title: l10n.unstuckScatteredStep1Title,
      instruction: l10n.unstuckScatteredStep1Instruction,
      action: l10n.unstuckScatteredStep1Action,
    ),
    (
      title: l10n.unstuckScatteredStep2Title,
      instruction: l10n.unstuckScatteredStep2Instruction,
      action: l10n.unstuckScatteredStep2Action,
    ),
    (
      title: l10n.unstuckScatteredStep3Title,
      instruction: l10n.unstuckScatteredStep3Instruction,
      action: l10n.unstuckScatteredStep3Action,
    ),
  ],
  UnstuckContext.overload => [
    (
      title: l10n.unstuckOverloadStep1Title,
      instruction: l10n.unstuckOverloadStep1Instruction,
      action: l10n.unstuckOverloadStep1Action,
    ),
    (
      title: l10n.unstuckOverloadStep2Title,
      instruction: l10n.unstuckOverloadStep2Instruction,
      action: l10n.unstuckOverloadStep2Action,
    ),
    (
      title: l10n.unstuckOverloadStep3Title,
      instruction: l10n.unstuckOverloadStep3Instruction,
      action: l10n.unstuckOverloadStep3Action,
    ),
  ],
  UnstuckContext.drained => [
    (
      title: l10n.unstuckDrainedStep1Title,
      instruction: l10n.unstuckDrainedStep1Instruction,
      action: l10n.unstuckDrainedStep1Action,
    ),
    (
      title: l10n.unstuckDrainedStep2Title,
      instruction: l10n.unstuckDrainedStep2Instruction,
      action: l10n.unstuckDrainedStep2Action,
    ),
    (
      title: l10n.unstuckDrainedStep3Title,
      instruction: l10n.unstuckDrainedStep3Instruction,
      action: l10n.unstuckDrainedStep3Action,
    ),
  ],
};

/// Os passos de [context], com os textos da pessoa no lugar dos passos 1 e 2
/// que ela escreveu.
List<UnstuckStepCopy> unstuckStepsFor(
  AppLocalizations l10n,
  UnstuckContext context,
  UnstuckOwnSteps? own,
) {
  final steps = lumenUnstuckSteps(l10n, context);
  final written = [own?.first ?? '', own?.second ?? '', ''];
  return [
    for (var i = 0; i < steps.length; i++)
      written[i].isEmpty
          ? steps[i]
          : (
              title: l10n.unstuckCustomStepTitle(i + 1),
              instruction: written[i],
              // "Abri" ou "Escolhi" não combinam com o texto da pessoa.
              action: l10n.unstuckStep1Action,
            ),
  ];
}

/// Instrução como título de tarefa: só a primeira frase, sem o ponto final.
String unstuckStepAsTask(String instruction) {
  final text = instruction.trim();
  final end = RegExp(r'[.!?]+(?=\s|$)|[。！？]').firstMatch(text);
  return end == null || end.start == 0 ? text : text.substring(0, end.start);
}

/// Compara títulos sem diferenciar maiúsculas, espaços e ponto final.
bool sameUnstuckTask(String a, String b) {
  String key(String raw) => raw
      .trim()
      .replaceFirst(RegExp(r'[.。]+$'), '')
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ');
  return key(a) == key(b);
}
