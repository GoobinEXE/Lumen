import 'package:flutter/material.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/calm_technique.dart';
import '../calm_copy.dart';
import 'calm_circle.dart';
import 'calm_countdown.dart';
import 'calm_stage.dart';

/// Respiração guiada: o que fazer agora, quantos segundos e quanto falta.
class CalmBreathing extends StatelessWidget {
  const CalmBreathing({
    super.key,
    required this.technique,
    required this.minutes,
    required this.haptics,
    required this.onDone,
    required this.onStop,
  });

  final CalmTechnique technique;
  final int minutes;
  final bool haptics;
  final VoidCallback onDone;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = AppColors.mutedText(theme.brightness == Brightness.dark);
    final phases = technique.breathPhases;
    return CalmCountdown(
      phases: phases,
      total: calmSessionLength(phases, minutes),
      haptics: haptics,
      onDone: onDone,
      builder: (context, moment, level) {
        final left =
            '${moment.secondsLeft ~/ 60}:'
            '${(moment.secondsLeft % 60).toString().padLeft(2, '0')}';
        return CalmStage(
          actions: [
            OutlinedButton(onPressed: onStop, child: Text(l10n.calmStop)),
          ],
          children: [
            CalmPhaseText(
              kind: moment.phase.kind,
              seconds: moment.phase.seconds,
            ),
            const SizedBox(height: 20),
            CalmCircle(
              size: CalmStage.circleSize(context),
              level: level,
              child: CalmCount(seconds: moment.phaseSecondsLeft),
            ),
            const SizedBox(height: 20),
            Text(
              l10n.calmTimeLeft(left),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: muted,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.calmDizzy,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
          ],
        );
      },
    );
  }
}

/// Instrução da fase. O leitor de tela ouve a instrução com a duração a cada
/// troca, sem depender do círculo.
class CalmPhaseText extends StatelessWidget {
  const CalmPhaseText({super.key, required this.kind, required this.seconds});

  final CalmPhaseKind kind;
  final int seconds;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = Theme.of(
      context,
    ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700);
    return Semantics(
      container: true,
      liveRegion: true,
      excludeSemantics: true,
      label: '${kind.label(l10n)}, ${l10n.calmSeconds(seconds)}',
      // A frase mais longa pode pedir duas linhas: a altura fica reservada
      // para o círculo não subir e descer entre as fases.
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: MediaQuery.textScalerOf(context).scale(64),
        ),
        child: Center(
          heightFactor: 1,
          child: Text(
            kind.label(l10n),
            textAlign: TextAlign.center,
            style: style,
          ),
        ),
      ),
    );
  }
}

/// Segundos que faltam na fase. Fica mudo no leitor de tela, que falaria todo
/// segundo por cima da instrução.
class CalmCount extends StatelessWidget {
  const CalmCount({super.key, required this.seconds});

  final int seconds;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ExcludeSemantics(
      child: Text(
        '$seconds',
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
        style: TextStyle(
          fontSize: 44,
          height: 1,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
          color: isDark ? AppColors.textLight : AppColors.sleepDeep,
        ),
      ),
    );
  }
}
