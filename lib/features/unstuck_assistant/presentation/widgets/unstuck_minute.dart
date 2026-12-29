import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../../core/icons/app_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/responsive.dart';
import 'unstuck_swap.dart';

/// Onde está o minuto do passo 3.
enum UnstuckMinutePhase { idle, running, done }

/// Anel do minuto com o que cabe embaixo dele: ligar, a dica durante a
/// contagem ou o fim, com o convite de repetir um passo.
class UnstuckMinute extends StatelessWidget {
  const UnstuckMinute({
    super.key,
    required this.active,
    required this.phase,
    required this.secondsLeft,
    required this.startLabel,
    required this.onStart,
    required this.onRepeat,
    this.repeatNotice,
  });

  static const totalSeconds = 60;

  /// `false` nos passos 1 e 2: o anel aparece esmaecido, sem controles.
  final bool active;
  final UnstuckMinutePhase phase;
  final int secondsLeft;
  final String startLabel;
  final VoidCallback onStart;
  final VoidCallback onRepeat;

  /// Resposta da escolha de repetir; ocupa o lugar do convite.
  final String? repeatNotice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final done = phase == UnstuckMinutePhase.done;
    final timerLabel =
        '${secondsLeft ~/ 60}:${(secondsLeft % 60).toString().padLeft(2, '0')}';

    final ring = SizedBox(
      width: 140,
      height: 140,
      child: CustomPaint(
        painter: _TimerRingPainter(
          progress: (totalSeconds - secondsLeft) / totalSeconds,
          trackColor: isDark
              ? AppColors.surfaceContainerHighestDark
              : AppColors.surfaceContainerHighestLight,
          progressColor: AppColors.unstuck,
        ),
        child: Center(
          child: done
              ? Icon(AppIcons.check, size: 52, color: unstuckInk(isDark))
              // Sem região viva: o leitor de tela falaria todo segundo por
              // cima do silêncio que o passo pede. O fim é que se anuncia.
              : Text(
                  timerLabel,
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.4),
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: phase == UnstuckMinutePhase.running
                        ? unstuckInk(isDark)
                        : theme.textTheme.bodyLarge?.color,
                  ),
                ),
        ),
      ),
    );

    return ExcludeSemantics(
      excluding: !active,
      child: AnimatedOpacity(
        opacity: active ? 1 : 0.32,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        child: Column(
          children: [
            // Largura toda: a troca pela pergunta não mexe no eixo.
            SizedBox(
              width: double.infinity,
              child: Center(child: ring),
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: _below(context, l10n, isDark),
            ),
          ],
        ),
      ),
    );
  }

  Widget _below(BuildContext context, AppLocalizations l10n, bool isDark) {
    if (!active) return const SizedBox.shrink();
    if (phase == UnstuckMinutePhase.idle) {
      return ElevatedButton.icon(
        onPressed: onStart,
        icon: const Icon(Icons.play_arrow_rounded),
        label: Text(startLabel, textAlign: TextAlign.center),
      );
    }
    final theme = Theme.of(context);
    final done = phase == UnstuckMinutePhase.done;
    final notice = repeatNotice;
    return Column(
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            done ? l10n.unstuckTimerDone : l10n.unstuckTimerHint,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: done
                  ? theme.textTheme.bodyLarge?.color
                  : AppColors.mutedText(isDark),
              fontWeight: done ? FontWeight.w600 : null,
            ),
          ),
        ),
        if (done && notice == null)
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: unstuckInk(isDark),
              minimumSize: const Size(0, kMinTapTarget),
            ),
            onPressed: onRepeat,
            child: Text(l10n.unstuckRepeatButton, textAlign: TextAlign.center),
          ),
        if (done && notice != null)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kMinTapTarget),
            child: Center(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  notice,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.mutedText(isDark),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Pergunta que toma o lugar do anel: qual dos dois passos vira tarefa diária.
class UnstuckRepeatQuestion extends StatelessWidget {
  const UnstuckRepeatQuestion({
    super.key,
    required this.options,
    required this.onPick,
    required this.onSkip,
  });

  final List<String> options;

  /// `null` enquanto a escolha está sendo gravada.
  final ValueChanged<String>? onPick;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final pick = onPick;
    final radius = BorderRadius.circular(AppRadii.input);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            l10n.unstuckRepeatQuestion,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final option in options)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Semantics(
              button: true,
              child: Material(
                color: AppColors.unstuck.withValues(
                  alpha: isDark ? 0.18 : 0.12,
                ),
                borderRadius: radius,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: pick == null ? null : () => pick(option),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: kMinTapTarget + 8,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            AppIcons.add,
                            size: 20,
                            color: unstuckInk(isDark),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              option,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.textTheme.bodyLarge?.color,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        Center(
          child: TextButton(
            style: TextButton.styleFrom(
              foregroundColor: AppColors.mutedText(isDark),
              minimumSize: const Size(0, kMinTapTarget),
            ),
            onPressed: onSkip,
            child: Text(l10n.unstuckRepeatSkip),
          ),
        ),
      ],
    );
  }
}

class _TimerRingPainter extends CustomPainter {
  _TimerRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 6;
    const stroke = 6.0;

    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    final active = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, track);
    // Arco vazio com ponta redonda deixaria um ponto coral no topo.
    if (progress <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      active,
    );
  }

  @override
  bool shouldRepaint(covariant _TimerRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor;
  }
}
