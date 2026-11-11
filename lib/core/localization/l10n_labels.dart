import 'package:noa/l10n/app_localizations.dart';

import '../../features/routine_mood/domain/mood_entry.dart';
import '../../features/state_of_mind/domain/state_of_mind_entry.dart';

extension FocusStateLabels on FocusState {
  String label(AppLocalizations l10n) {
    switch (this) {
      case FocusState.focused:
        return l10n.focusFocused;
      case FocusState.hyperfocus:
        return l10n.focusHyperfocus;
      case FocusState.scattered:
        return l10n.focusScattered;
      case FocusState.paralyzed:
        return l10n.focusParalyzed;
    }
  }

  String description(AppLocalizations l10n) {
    switch (this) {
      case FocusState.focused:
        return l10n.focusFocusedDesc;
      case FocusState.hyperfocus:
        return l10n.focusHyperfocusDesc;
      case FocusState.scattered:
        return l10n.focusScatteredDesc;
      case FocusState.paralyzed:
        return l10n.focusParalyzedDesc;
    }
  }
}

extension EnergyLevelLabels on EnergyLevel {
  String label(AppLocalizations l10n) {
    switch (this) {
      case EnergyLevel.drained:
        return l10n.energyDrained;
      case EnergyLevel.low:
        return l10n.energyLow;
      case EnergyLevel.balanced:
        return l10n.energyBalanced;
      case EnergyLevel.energized:
        return l10n.energyEnergized;
      case EnergyLevel.hyper:
        return l10n.energyHyper;
    }
  }

  String description(AppLocalizations l10n) {
    switch (this) {
      case EnergyLevel.drained:
        return l10n.energyDrainedDesc;
      case EnergyLevel.low:
        return l10n.energyLowDesc;
      case EnergyLevel.balanced:
        return l10n.energyBalancedDesc;
      case EnergyLevel.energized:
        return l10n.energyEnergizedDesc;
      case EnergyLevel.hyper:
        return l10n.energyHyperDesc;
    }
  }
}

/// Palavra do humor na escala 1 a 5 do Check-in: a mesma dos botões, para o
/// registro mostrar o que a pessoa tocou.
String checkInValenceLabel(AppLocalizations l10n, int scale) {
  switch (scale) {
    case 1:
      return l10n.valenceVeryBad;
    case 2:
      return l10n.valenceHeavy;
    case 4:
      return l10n.valenceGood;
    case 5:
      return l10n.valenceExcellent;
    default:
      return l10n.valenceNeutral;
  }
}

extension MoodEntryLabels on MoodEntry {
  String valenceLabel(AppLocalizations l10n) =>
      checkInValenceLabel(l10n, valence);
}

extension StateOfMindEntryLabels on StateOfMindEntry {
  /// Registro feito no Lumen usa a palavra do Check-in. O que veio do app
  /// Saúde mantém a escala de lá.
  String valenceLabel(AppLocalizations l10n) {
    if (source == StateOfMindSource.lumen) {
      return checkInValenceLabel(l10n, valenceAsCheckinScale);
    }
    if (valence <= -0.6) return l10n.somValenceVeryUnpleasant;
    if (valence <= -0.2) return l10n.somValenceUnpleasant;
    if (valence < 0.2) return l10n.somValenceNeutral;
    if (valence < 0.6) return l10n.somValencePleasant;
    return l10n.somValenceVeryPleasant;
  }
}

/// Quantidade do estoque com a unidade da forma do remédio: cápsula,
/// comprimido ou dose (líquido e gotas não têm unidade contável).
String medicationUnitsLabel(AppLocalizations l10n, String? shape, int count) {
  switch (shape) {
    case 'tablet':
      return l10n.tabletsCount(count);
    case 'liquid':
    case 'drop':
      return l10n.dosesCount(count);
    default:
      return l10n.capsulesCount(count);
  }
}

/// Rótulo do campo de estoque no cadastro, pela mesma forma.
String medicationStockFieldLabel(AppLocalizations l10n, String? shape) {
  switch (shape) {
    case 'tablet':
      return l10n.medTabletsInBoxLabel;
    case 'liquid':
    case 'drop':
      return l10n.medDosesInBottleLabel;
    default:
      return l10n.medCapsulesInBottleLabel;
  }
}
