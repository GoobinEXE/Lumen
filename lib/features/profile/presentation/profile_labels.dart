import 'package:noa/l10n/app_localizations.dart';

import '../domain/care_context.dart';
import '../domain/voice_tone_profile.dart';

/// Rótulo humanizado de cada perfil de tom de voz.
String voiceToneLabel(AppLocalizations l10n, VoiceToneProfile tone) {
  switch (tone.register) {
    case VoiceToneProfile.relaxed:
      return l10n.voiceToneRelaxed;
    case VoiceToneProfile.neutral:
      return l10n.voiceToneNeutral;
    case VoiceToneProfile.formal:
      return l10n.voiceToneFormal;
    // `register` já troca os valores antigos por gênero por casual.
    case VoiceToneProfile.casual:
    case VoiceToneProfile.femaleAdult:
    case VoiceToneProfile.girlYouth:
    case VoiceToneProfile.boyYouth:
      return l10n.voiceToneCasual;
  }
}

/// Códigos estáveis de sexo biológico, os mesmos do app de saúde.
const List<String> biologicalSexCodes = ['female', 'male', 'other'];

/// Rótulo do código de sexo biológico; código desconhecido volta como está.
String biologicalSexLabel(AppLocalizations l10n, String code) {
  switch (code) {
    case 'male':
      return l10n.biologicalSexMale;
    case 'female':
      return l10n.biologicalSexFemale;
    case 'other':
      return l10n.biologicalSexOther;
    default:
      return code;
  }
}

/// Rótulo da situação informada pela pessoa.
String careStatusLabel(AppLocalizations l10n, CareStatus status) {
  switch (status) {
    case CareStatus.diagnosed:
      return l10n.careStatusDiagnosed;
    case CareStatus.inEvaluation:
      return l10n.careStatusInEvaluation;
  }
}

/// Rótulo do tipo informado pelo profissional, segundo a pessoa.
String carePresentationLabel(AppLocalizations l10n, CarePresentation value) {
  switch (value) {
    case CarePresentation.inattentive:
      return l10n.carePresentationInattentive;
    case CarePresentation.hyperactive:
      return l10n.carePresentationHyperactive;
    case CarePresentation.combined:
      return l10n.carePresentationCombined;
    case CarePresentation.notSure:
      return l10n.carePresentationNotSure;
  }
}
