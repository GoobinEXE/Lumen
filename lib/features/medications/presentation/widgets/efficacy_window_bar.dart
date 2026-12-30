import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/localization/locale_provider.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/responsive.dart';
import '../../domain/efficacy_window.dart';
import '../../domain/medication_catalog.dart';
import '../../domain/medication_log.dart';

/// Janela da dose tomada, desenhada só para remédio do catálogo que age por
/// dose. Os tempos vêm do perfil ([profile]), escalados pela duração que a
/// pessoa ajustou.
class EfficacyWindowBar extends ConsumerWidget {
  final MedicationLog log;
  final DoseEffectProfile profile;
  final int durationHours;

  /// As dicas de fim de efeito (lanche, água, cansaço) são de estimulante.
  final bool isStimulant;

  const EfficacyWindowBar({
    super.key,
    required this.log,
    required this.profile,
    required this.durationHours,
    this.isStimulant = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (log.takenAt == null) return const SizedBox.shrink();

    final l10n = ref.watch(appLocalizationsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final takenTime = log.takenAt!;
    final window = EfficacyWindow.fromProfile(
      takenAt: takenTime,
      profile: profile,
      durationHours: durationHours,
    );
    final peakStart = window.peakStart;
    final peakEnd = window.peakEnd;
    final crashTime = window.crashTime;

    final timeFormat = DateFormat.Hm(l10n.localeName);
    final now = DateTime.now();
    final phase = window.phaseAt(now);
    final muted = isDark ? AppColors.textMutedDark : AppColors.textMuted;

    // Uma frase com a hora que importa agora, no lugar de três rótulos.
    final currentPeakEnd = window.peaks
        .where((p) => !now.isBefore(p.$1) && now.isBefore(p.$2))
        .map((p) => p.$2)
        .firstOrNull;
    final nextPeak = window.nextPeakAfter(now) ?? peakStart;
    final (String status, String timeText, Color tone) = switch (phase) {
      EfficacyPhase.starting => (
        l10n.efficacyPhaseStarting,
        l10n.efficacyStartsAround(timeFormat.format(window.onsetAt)),
        muted,
      ),
      EfficacyPhase.between => (
        l10n.efficacyPhaseBetween,
        l10n.efficacyNextPeakAt(timeFormat.format(nextPeak)),
        AppColors.primary,
      ),
      EfficacyPhase.rising => (
        window.hasOnset
            ? l10n.efficacyPhaseRising
            : l10n.efficacyPhaseBeforePeak,
        l10n.efficacyPeakFrom(timeFormat.format(nextPeak)),
        AppColors.primary,
      ),
      EfficacyPhase.peak => (
        l10n.efficacyPhasePeak,
        l10n.efficacyUntil(timeFormat.format(currentPeakEnd ?? peakEnd)),
        AppColors.primary,
      ),
      EfficacyPhase.waning when window.openEnded => (
        l10n.efficacyPhaseAfterPeak,
        l10n.efficacyLongEffect,
        muted,
      ),
      EfficacyPhase.waning => (
        l10n.efficacyPhaseWaning,
        l10n.efficacyEndsAround(timeFormat.format(crashTime)),
        AppColors.unstuck,
      ),
      EfficacyPhase.ended => (
        l10n.efficacyEnded,
        l10n.efficacyEndedAt(timeFormat.format(crashTime)),
        muted,
      ),
    };

    return RepaintBoundary(
      child: Semantics(
        container: true,
        label: window.openEnded
            ? '$status, $timeText'
            : l10n.efficacySemantics(
                durationHours,
                timeFormat.format(peakStart),
                timeFormat.format(peakEnd),
                timeFormat.format(crashTime),
              ),
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: 8,
                    runSpacing: 2,
                    children: [
                      Text(
                        status,
                        style: TextStyle(
                          fontSize: kMinBodySecondary,
                          fontWeight: FontWeight.w600,
                          color: tone,
                        ),
                      ),
                      Text(
                        timeText,
                        style: TextStyle(
                          fontSize: kMinBodySecondary,
                          color: muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (!window.openEnded)
                ExcludeSemantics(
                  child: _DoseTimeline(
                    peaks: [
                      for (final peak in window.peaks)
                        (
                          window.fractionAt(peak.$1),
                          window.fractionAt(peak.$2),
                        ),
                    ],
                    now: window.fractionAt(now),
                    ended: phase == EfficacyPhase.ended,
                    isDark: isDark,
                  ),
                ),
              if (isStimulant && window.isEnding(now)) ...[
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(
                        AppIcons.water,
                        size: 16,
                        color: AppColors.unstuck,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.efficacyEndingSoon(timeFormat.format(crashTime)),
                        style: const TextStyle(
                          fontSize: kMinBodySecondary,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ] else if (isStimulant &&
                  now.isAfter(peakEnd) &&
                  now.isBefore(crashTime.add(const Duration(hours: 2)))) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.efficacyAdhdTip,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: kMinBodySecondary,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Linha fina da dose: trilho até o fim cadastrado, faixa do pico e o ponto
/// de agora. Sem gradiente nem animação; com Reduzir movimento nada muda.
class _DoseTimeline extends StatelessWidget {
  const _DoseTimeline({
    required this.peaks,
    required this.now,
    required this.ended,
    required this.isDark,
  });

  /// Trechos de pico, de 0 a 1.
  final List<(double, double)> peaks;
  final double now;
  final bool ended;
  final bool isDark;

  static const double _track = 4;
  static const double _dot = 10;

  @override
  Widget build(BuildContext context) {
    final rail = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.07);
    final peak = AppColors.primary.withValues(alpha: isDark ? 0.35 : 0.25);
    final fill = ended ? rail : AppColors.primary;
    return SizedBox(
      height: _dot,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final top = (_dot - _track) / 2;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: top,
                height: _track,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: rail,
                    borderRadius: BorderRadius.circular(_track),
                  ),
                ),
              ),
              for (final band in peaks)
                Positioned(
                  left: width * band.$1,
                  width: width * (band.$2 - band.$1),
                  top: top,
                  height: _track,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: peak,
                      borderRadius: BorderRadius.circular(_track),
                    ),
                  ),
                ),
              if (!ended) ...[
                Positioned(
                  left: 0,
                  width: width * now,
                  top: top,
                  height: _track,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: fill,
                      borderRadius: BorderRadius.circular(_track),
                    ),
                  ),
                ),
                Positioned(
                  left: (width * now - _dot / 2).clamp(0.0, width - _dot),
                  top: 0,
                  width: _dot,
                  height: _dot,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isDark ? AppColors.cardDark : Colors.white,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
