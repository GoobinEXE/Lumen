import 'package:flutter/material.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/pattern_labels.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../domain/pattern_finding.dart';

/// Cor de destaque dos padrões. No claro usa o teal escuro, porque o
/// `primary` fica em 2,8:1 sobre o card branco e a barra pede 3:1.
Color patternAccent(bool isDark) =>
    isDark ? AppColors.primaryLight : AppColors.success;

/// Um padrão encontrado: frase, barras com e sem o fator, dias e ação.
class PatternFindingCard extends StatelessWidget {
  const PatternFindingCard({
    super.key,
    required this.finding,
    required this.l10n,
    this.growBars = false,
  });

  final PatternFinding finding;
  final AppLocalizations l10n;

  /// As barras crescem do zero só na primeira vez que o card aparece.
  final bool growBars;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final ink = theme.colorScheme.onSurface;
    final body = theme.textTheme.bodyMedium?.copyWith(color: ink);

    return GlassSurface(
      padding: const EdgeInsets.all(AppSpacing.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              patternTitle(l10n, finding.rule),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: PatternConfidenceBadge(finding: finding, l10n: l10n),
          ),
          const SizedBox(height: 12),
          Text(patternSentence(l10n, finding), style: body),
          const SizedBox(height: 16),
          Text(
            patternOutcomeLabel(l10n, finding.outcome),
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          _RateBar(
            label: patternWithLabel(l10n, finding.rule),
            group: finding.withFactor,
            color: patternAccent(isDark),
            highlighted: true,
            grow: growBars,
            l10n: l10n,
          ),
          const SizedBox(height: 12),
          _RateBar(
            label: patternWithoutLabel(l10n, finding.rule),
            group: finding.withoutFactor,
            color: AppColors.mutedText(isDark).withValues(alpha: 0.7),
            highlighted: false,
            grow: growBars,
            l10n: l10n,
          ),
          const SizedBox(height: 12),
          Text(
            l10n.patternsBasedOn(finding.basedOnDays),
            style: theme.textTheme.bodySmall,
          ),
          if (finding.status == PatternStatus.emerging) ...[
            const SizedBox(height: 2),
            Text(
              l10n.patternConfidenceEmergingHint,
              style: theme.textTheme.bodySmall,
            ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(
                  AppIcons.tip,
                  size: 20,
                  applyTextScaling: true,
                  color: patternAccent(isDark),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(patternAdvice(l10n, finding.rule), style: body),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Selo de confiança. Consistente é preenchido com check; inicial é só
/// contorno com ampulheta: a diferença não depende da cor.
class PatternConfidenceBadge extends StatelessWidget {
  const PatternConfidenceBadge({
    super.key,
    required this.finding,
    required this.l10n,
  });

  final PatternFinding finding;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final consistent = finding.status == PatternStatus.consistent;
    final accent = patternAccent(isDark);
    final muted = AppColors.mutedText(isDark);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: consistent
            ? accent.withValues(alpha: isDark ? 0.2 : 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(
          color: consistent
              ? Colors.transparent
              : muted.withValues(alpha: 0.55),
        ),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(8, 3, 10, 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              consistent ? AppIcons.check : AppIcons.early,
              size: 14,
              applyTextScaling: true,
              color: consistent ? accent : muted,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                patternStatusLabel(l10n, finding),
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: kMinBodySecondary,
                  fontWeight: FontWeight.w600,
                  color: consistent ? theme.colorScheme.onSurface : muted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Uma barra de 0 a 100% com o rótulo e "7 de 10" em cima.
class _RateBar extends StatelessWidget {
  const _RateBar({
    required this.label,
    required this.group,
    required this.color,
    required this.highlighted,
    required this.grow,
    required this.l10n,
  });

  static const double _height = 10;
  static const _growCurve = Cubic(0.23, 1, 0.32, 1);

  final String label;
  final PatternGroup group;
  final Color color;
  final bool highlighted;
  final bool grow;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final ink = theme.colorScheme.onSurface;

    return Semantics(
      container: true,
      label: l10n.patternBarSemantics(label, group.hits, group.days),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Com letra grande o valor desce para a linha de baixo em vez de
          // apertar o rótulo.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 12,
            children: [
              Text(
                label,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: highlighted ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
              Text(
                l10n.patternDaysOf(group.hits, group.days),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
                  color: ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          RepaintBoundary(
            child: TweenAnimationBuilder<double>(
              tween: Tween(
                begin: grow && !reduceMotion ? 0 : group.rate,
                end: group.rate,
              ),
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 280),
              curve: _growCurve,
              builder: (context, rate, _) => CustomPaint(
                size: const Size(double.infinity, _height),
                painter: PatternRatePainter(
                  rate: rate,
                  color: color,
                  track: isDark
                      ? AppColors.surfaceContainerHighestDark
                      : AppColors.surfaceContainerHighLight,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PatternRatePainter extends CustomPainter {
  const PatternRatePainter({
    required this.rate,
    required this.color,
    required this.track,
  });

  /// De 0 a 1, na mesma escala para as duas barras.
  final double rate;
  final Color color;
  final Color track;

  static const _radius = Radius.circular(4);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, _radius),
      Paint()..color = track,
    );
    final width = size.width * rate.clamp(0.0, 1.0);
    if (width <= 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & Size(width, size.height), _radius),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(PatternRatePainter old) =>
      old.rate != rate || old.color != color || old.track != track;
}
