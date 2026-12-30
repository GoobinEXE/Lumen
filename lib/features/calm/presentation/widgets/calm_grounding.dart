import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../../core/theme/app_colors.dart';
import '../calm_copy.dart';
import 'calm_breathing.dart';
import 'calm_circle.dart';
import 'calm_stage.dart';

/// 5-4-3-2-1: um sentido por vez, no ritmo da pessoa, sem relógio.
class CalmGrounding extends StatefulWidget {
  const CalmGrounding({super.key, required this.onDone, required this.onStop});

  final VoidCallback onDone;
  final VoidCallback onStop;

  @override
  State<CalmGrounding> createState() => _CalmGroundingState();
}

class _CalmGroundingState extends State<CalmGrounding> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final steps = groundingSteps(l10n);
    final (count, instruction) = steps[_index];
    final last = _index == steps.length - 1;
    return CalmStage(
      actions: [
        ElevatedButton(
          onPressed: () {
            HapticFeedback.selectionClick();
            if (last) {
              widget.onDone();
            } else {
              setState(() => _index++);
            }
          },
          child: Text(last ? l10n.calmFinish : l10n.calmNext),
        ),
        CalmTextButton(
          label: l10n.calmStop,
          color: AppColors.mutedText(isDark),
          onPressed: widget.onStop,
        ),
      ],
      children: [
        CalmCircle(
          size: CalmStage.circleSize(context) * 0.7,
          level: AlwaysStoppedAnimation(count / steps.length),
          child: CalmCount(seconds: count),
        ),
        const SizedBox(height: 28),
        Semantics(
          container: true,
          liveRegion: true,
          child: Text(
            instruction,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.calmStepOf(_index + 1, steps.length),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: AppColors.mutedText(isDark),
          ),
        ),
      ],
    );
  }
}
