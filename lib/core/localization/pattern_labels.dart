import 'package:noa/l10n/app_localizations.dart';

import '../../features/sleep_analytics/domain/pattern_finding.dart';

/// Textos das comparações. O domínio não lê o catálogo de tradução.
String patternTitle(AppLocalizations l10n, PatternRule rule) => switch (rule) {
  PatternRule.remHardDay => l10n.patternRemHardDayTitle,
  PatternRule.shortSleepHardDay => l10n.patternShortSleepHardDayTitle,
  PatternRule.lateBedtimeHardDay => l10n.patternLateBedtimeHardDayTitle,
  PatternRule.hrvHardDay => l10n.patternHrvHardDayTitle,
  PatternRule.movementHardDay => l10n.patternMovementHardDayTitle,
  PatternRule.daylightLowMood => l10n.patternDaylightLowMoodTitle,
  PatternRule.noiseOverload => l10n.patternNoiseOverloadTitle,
  PatternRule.workdayOverload => l10n.patternWorkdayOverloadTitle,
  PatternRule.goodSleepGoodDay => l10n.patternGoodSleepGoodDayTitle,
  PatternRule.exerciseGoodDay => l10n.patternExerciseGoodDayTitle,
  PatternRule.alcoholRem => l10n.patternAlcoholRemTitle,
  PatternRule.caffeineShortNight => l10n.patternCaffeineShortNightTitle,
};

String patternSentence(AppLocalizations l10n, PatternFinding f) {
  final a = f.withFactor;
  final b = f.withoutFactor;
  return switch (f.rule) {
    PatternRule.remHardDay => l10n.patternRemHardDayDesc(
      a.hits,
      a.days,
      b.hits,
      b.days,
    ),
    PatternRule.shortSleepHardDay => l10n.patternShortSleepHardDayDesc(
      a.hits,
      a.days,
      b.hits,
      b.days,
    ),
    PatternRule.lateBedtimeHardDay => l10n.patternLateBedtimeHardDayDesc(
      a.hits,
      a.days,
      b.hits,
      b.days,
    ),
    PatternRule.hrvHardDay => l10n.patternHrvHardDayDesc(
      a.hits,
      a.days,
      b.hits,
      b.days,
    ),
    PatternRule.movementHardDay => l10n.patternMovementHardDayDesc(
      a.hits,
      a.days,
      b.hits,
      b.days,
    ),
    PatternRule.daylightLowMood => l10n.patternDaylightLowMoodDesc(
      a.hits,
      a.days,
      b.hits,
      b.days,
    ),
    PatternRule.noiseOverload => l10n.patternNoiseOverloadDesc(
      a.hits,
      a.days,
      b.hits,
      b.days,
    ),
    PatternRule.workdayOverload => l10n.patternWorkdayOverloadDesc(
      a.hits,
      a.days,
      b.hits,
      b.days,
    ),
    PatternRule.goodSleepGoodDay => l10n.patternGoodSleepGoodDayDesc(
      a.hits,
      a.days,
      b.hits,
      b.days,
    ),
    PatternRule.exerciseGoodDay => l10n.patternExerciseGoodDayDesc(
      a.hits,
      a.days,
      b.hits,
      b.days,
    ),
    PatternRule.alcoholRem => l10n.patternAlcoholRemDesc(
      a.hits,
      a.days,
      b.hits,
      b.days,
    ),
    PatternRule.caffeineShortNight => l10n.patternCaffeineShortNightDesc(
      a.hits,
      a.days,
      b.hits,
      b.days,
    ),
  };
}

/// Rótulo curto da barra dos dias com o fator.
String patternWithLabel(AppLocalizations l10n, PatternRule rule) =>
    switch (rule) {
      PatternRule.remHardDay => l10n.patternRemHardDayWith,
      PatternRule.shortSleepHardDay => l10n.patternShortSleepHardDayWith,
      PatternRule.lateBedtimeHardDay => l10n.patternLateBedtimeHardDayWith,
      PatternRule.hrvHardDay => l10n.patternHrvHardDayWith,
      PatternRule.movementHardDay => l10n.patternMovementHardDayWith,
      PatternRule.daylightLowMood => l10n.patternDaylightLowMoodWith,
      PatternRule.noiseOverload => l10n.patternNoiseOverloadWith,
      PatternRule.workdayOverload => l10n.patternWorkdayOverloadWith,
      PatternRule.goodSleepGoodDay => l10n.patternGoodSleepGoodDayWith,
      PatternRule.exerciseGoodDay => l10n.patternExerciseGoodDayWith,
      PatternRule.alcoholRem => l10n.patternAlcoholRemWith,
      PatternRule.caffeineShortNight => l10n.patternCaffeineShortNightWith,
    };

/// Rótulo curto da barra dos outros dias.
String patternWithoutLabel(AppLocalizations l10n, PatternRule rule) =>
    switch (rule) {
      PatternRule.remHardDay => l10n.patternRemHardDayWithout,
      PatternRule.shortSleepHardDay => l10n.patternShortSleepHardDayWithout,
      PatternRule.lateBedtimeHardDay => l10n.patternLateBedtimeHardDayWithout,
      PatternRule.hrvHardDay => l10n.patternHrvHardDayWithout,
      PatternRule.movementHardDay => l10n.patternMovementHardDayWithout,
      PatternRule.daylightLowMood => l10n.patternDaylightLowMoodWithout,
      PatternRule.noiseOverload => l10n.patternNoiseOverloadWithout,
      PatternRule.workdayOverload => l10n.patternWorkdayOverloadWithout,
      PatternRule.goodSleepGoodDay => l10n.patternGoodSleepGoodDayWithout,
      PatternRule.exerciseGoodDay => l10n.patternExerciseGoodDayWithout,
      PatternRule.alcoholRem => l10n.patternAlcoholRemWithout,
      PatternRule.caffeineShortNight => l10n.patternCaffeineShortNightWithout,
    };

/// Uma ação concreta para a pessoa.
String patternAdvice(AppLocalizations l10n, PatternRule rule) => switch (rule) {
  PatternRule.remHardDay => l10n.patternRemHardDayAdvice,
  PatternRule.shortSleepHardDay => l10n.patternShortSleepHardDayAdvice,
  PatternRule.lateBedtimeHardDay => l10n.patternLateBedtimeHardDayAdvice,
  PatternRule.hrvHardDay => l10n.patternHrvHardDayAdvice,
  PatternRule.movementHardDay => l10n.patternMovementHardDayAdvice,
  PatternRule.daylightLowMood => l10n.patternDaylightLowMoodAdvice,
  PatternRule.noiseOverload => l10n.patternNoiseOverloadAdvice,
  PatternRule.workdayOverload => l10n.patternWorkdayOverloadAdvice,
  PatternRule.goodSleepGoodDay => l10n.patternGoodSleepGoodDayAdvice,
  PatternRule.exerciseGoodDay => l10n.patternExerciseGoodDayAdvice,
  PatternRule.alcoholRem => l10n.patternAlcoholRemAdvice,
  PatternRule.caffeineShortNight => l10n.patternCaffeineShortNightAdvice,
};

/// O que as barras contam.
String patternOutcomeLabel(AppLocalizations l10n, PatternOutcome outcome) =>
    switch (outcome) {
      PatternOutcome.hardDay => l10n.patternOutcomeHardDay,
      PatternOutcome.lowMood => l10n.patternOutcomeLowMood,
      PatternOutcome.overload => l10n.patternOutcomeOverload,
      PatternOutcome.goodDay => l10n.patternOutcomeGoodDay,
      PatternOutcome.lowRem => l10n.patternOutcomeLowRem,
      PatternOutcome.shortNight => l10n.patternOutcomeShortNight,
    };

/// "Padrão consistente" ou "Sinal inicial"; nas outras, quantos dias foram
/// comparados.
String patternStatusLabel(AppLocalizations l10n, PatternFinding f) =>
    switch (f.status) {
      PatternStatus.consistent => l10n.patternConfidenceConsistent,
      PatternStatus.emerging => l10n.patternConfidenceEmerging,
      PatternStatus.noDifference => l10n.patternNoDifference(f.basedOnDays),
      PatternStatus.tooFewDays => l10n.patternTooFewDays(f.basedOnDays),
    };

/// Linha para PDF, WhatsApp e card: a frase com os dias e a confiança.
String patternExportText(AppLocalizations l10n, PatternFinding f) =>
    l10n.patternExportSentence(
      patternSentence(l10n, f),
      patternStatusLabel(l10n, f),
    );
