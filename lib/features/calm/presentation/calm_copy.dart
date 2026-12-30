import 'package:flutter/material.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/calm_session.dart';
import '../domain/calm_technique.dart';

/// Azul calmo da paleta: longe do coral do Primeiro passo e do vermelho.
const calmColor = AppColors.sleepLight;

/// Tom de texto e ícone legível sobre o fundo do app.
Color calmInk(bool isDark) => isDark ? calmColor : AppColors.sleepDeep;

extension CalmTechniqueLabels on CalmTechnique {
  String label(AppLocalizations l10n) => switch (this) {
    CalmTechnique.longExhale => l10n.calmTechLongExhale,
    CalmTechnique.cyclicSigh => l10n.calmTechSigh,
    CalmTechnique.box => l10n.calmTechBox,
    CalmTechnique.grounding => l10n.calmTechGrounding,
    CalmTechnique.muscles => l10n.calmTechMuscles,
  };

  String description(AppLocalizations l10n) => switch (this) {
    CalmTechnique.longExhale => l10n.calmTechLongExhaleDesc,
    CalmTechnique.cyclicSigh => l10n.calmTechSighDesc,
    CalmTechnique.box => l10n.calmTechBoxDesc,
    CalmTechnique.grounding => l10n.calmTechGroundingDesc,
    CalmTechnique.muscles => l10n.calmTechMusclesDesc,
  };

  String about(AppLocalizations l10n) => switch (this) {
    CalmTechnique.longExhale => l10n.calmAboutLongExhale,
    CalmTechnique.cyclicSigh => l10n.calmAboutSigh,
    CalmTechnique.box => l10n.calmAboutBox,
    CalmTechnique.grounding => l10n.calmAboutGrounding,
    CalmTechnique.muscles => l10n.calmAboutMuscles,
  };
}

extension CalmPhaseLabels on CalmPhaseKind {
  String label(AppLocalizations l10n) => switch (this) {
    CalmPhaseKind.inhale => l10n.calmPhaseInhale,
    CalmPhaseKind.topUp => l10n.calmPhaseTopUp,
    CalmPhaseKind.hold => l10n.calmPhaseHold,
    CalmPhaseKind.exhale => l10n.calmPhaseExhale,
    CalmPhaseKind.rest => l10n.calmPhaseRest,
    CalmPhaseKind.tense => l10n.calmPhaseTense,
    CalmPhaseKind.release => l10n.calmPhaseRelease,
  };
}

extension CalmMuscleLabels on CalmMuscleGroup {
  String label(AppLocalizations l10n) => switch (this) {
    CalmMuscleGroup.hands => l10n.calmMuscleHands,
    CalmMuscleGroup.shoulders => l10n.calmMuscleShoulders,
    CalmMuscleGroup.face => l10n.calmMuscleFace,
    CalmMuscleGroup.legs => l10n.calmMuscleLegs,
    CalmMuscleGroup.feet => l10n.calmMuscleFeet,
  };

  String description(AppLocalizations l10n) => switch (this) {
    CalmMuscleGroup.hands => l10n.calmMuscleHandsDesc,
    CalmMuscleGroup.shoulders => l10n.calmMuscleShouldersDesc,
    CalmMuscleGroup.face => l10n.calmMuscleFaceDesc,
    CalmMuscleGroup.legs => l10n.calmMuscleLegsDesc,
    CalmMuscleGroup.feet => l10n.calmMuscleFeetDesc,
  };
}

extension CalmAnswerLabels on CalmAnswer {
  String label(AppLocalizations l10n) => switch (this) {
    CalmAnswer.better => l10n.calmBetter,
    CalmAnswer.same => l10n.calmSame,
    CalmAnswer.worse => l10n.calmWorse,
  };

  String reply(AppLocalizations l10n) => switch (this) {
    CalmAnswer.better => l10n.calmReplyBetter,
    CalmAnswer.same => l10n.calmReplySame,
    CalmAnswer.worse => l10n.calmReplyWorse,
  };
}

/// Quantos itens notar em cada sentido, com a instrução.
List<(int, String)> groundingSteps(AppLocalizations l10n) => [
  (5, l10n.calmGround5),
  (4, l10n.calmGround4),
  (3, l10n.calmGround3),
  (2, l10n.calmGround2),
  (1, l10n.calmGround1),
];

/// Fontes conferidas em 2026-12-28. O título fica no idioma da publicação.
const calmSources = <(String, String)>[
  (
    'Magnon et al., 2021. Scientific Reports',
    'https://pmc.ncbi.nlm.nih.gov/articles/PMC8481564/',
  ),
  (
    'Balban et al., 2023. Cell Reports Medicine',
    'https://pmc.ncbi.nlm.nih.gov/articles/PMC9873947/',
  ),
  (
    'Sherwood Forest Hospitals NHS. Breathing exercises',
    'https://sfh-tr.nhs.uk/media/o3fpizwx/breathing-exercises-leaflet.pdf',
  ),
  (
    'Royal Berkshire NHS, 2026. Grounding techniques to help with anxiety',
    'https://www.royalberkshire.nhs.uk/media/0ptda3ym/grounding-techniques-to-help-with-anxiety_apr26.pdf',
  ),
  (
    'Oxford Health NHS. Progressive muscle relaxation',
    'https://www.oxfordhealth.nhs.uk/camhs/self-care/sleep/relaxation/progressive-muscle-relaxation/',
  ),
  (
    'NHS. Panic disorder',
    'https://www.nhs.uk/mental-health/conditions/panic-disorder/',
  ),
  ('NHS. Chest pain', 'https://www.nhs.uk/symptoms/chest-pain/'),
  (
    'NHS. Shortness of breath',
    'https://www.nhs.uk/symptoms/shortness-of-breath/',
  ),
  ('NHS. Fainting', 'https://www.nhs.uk/symptoms/fainting/'),
  (
    'Ministério da Saúde. SAMU 192',
    'https://www.gov.br/saude/pt-br/composicao/saes/samu-192',
  ),
  ('CVV. Ligue 188', 'https://cvv.org.br/ligue-188/'),
];
