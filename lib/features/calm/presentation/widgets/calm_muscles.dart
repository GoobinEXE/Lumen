import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/calm_technique.dart';
import '../calm_copy.dart';
import 'calm_breathing.dart';
import 'calm_circle.dart';
import 'calm_countdown.dart';
import 'calm_stage.dart';

/// Apertar e soltar, um grupo por vez. A pessoa liga cada um ou pula; depois
/// de soltar, o próximo espera por ela.
class CalmMuscles extends StatefulWidget {
  const CalmMuscles({
    super.key,
    required this.haptics,
    required this.onDone,
    required this.onStop,
  });

  final bool haptics;
  final VoidCallback onDone;
  final VoidCallback onStop;

  @override
  State<CalmMuscles> createState() => _CalmMusclesState();
}

class _CalmMusclesState extends State<CalmMuscles> {
  int _index = 0;
  bool _running = false;

  void _next() {
    if (_index == CalmMuscleGroup.values.length - 1) {
      widget.onDone();
      return;
    }
    setState(() {
      _index++;
      _running = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = AppColors.mutedText(theme.brightness == Brightness.dark);
    const groups = CalmMuscleGroup.values;
    final group = groups[_index];
    final title = Text(
      group.label(l10n),
      textAlign: TextAlign.center,
      style: theme.textTheme.titleMedium?.copyWith(color: muted),
    );
    final size = CalmStage.circleSize(context) * 0.8;

    if (_running) {
      return CalmCountdown(
        key: ValueKey(group),
        phases: musclePhases,
        total: muscleRound,
        haptics: widget.haptics,
        onDone: _next,
        builder: (context, moment, level) => CalmStage(
          actions: [
            OutlinedButton(
              onPressed: widget.onStop,
              child: Text(l10n.calmStop),
            ),
          ],
          children: [
            title,
            const SizedBox(height: 8),
            CalmPhaseText(
              kind: moment.phase.kind,
              seconds: moment.phase.seconds,
            ),
            const SizedBox(height: 20),
            CalmCircle(
              size: size,
              level: level,
              child: CalmCount(seconds: moment.phaseSecondsLeft),
            ),
          ],
        ),
      );
    }

    return CalmStage(
      actions: [
        ElevatedButton(
          onPressed: () => setState(() => _running = true),
          child: Text(l10n.calmMuscleStart, textAlign: TextAlign.center),
        ),
        CalmTextButton(
          label: l10n.calmMuscleSkip,
          color: calmInk(theme.brightness == Brightness.dark),
          onPressed: () {
            HapticFeedback.selectionClick();
            _next();
          },
        ),
        CalmTextButton(
          label: l10n.calmStop,
          color: muted,
          onPressed: widget.onStop,
        ),
      ],
      children: [
        Semantics(
          container: true,
          liveRegion: true,
          child: Column(
            children: [
              title,
              const SizedBox(height: 8),
              Text(
                group.description(l10n),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          l10n.calmMusclePain,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 12),
        Text(
          l10n.calmStepOf(_index + 1, groups.length),
          style: theme.textTheme.bodyMedium?.copyWith(color: muted),
        ),
      ],
    );
  }
}
