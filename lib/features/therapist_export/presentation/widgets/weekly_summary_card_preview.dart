import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/localization/pattern_labels.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../routine_mood/domain/mood_entry.dart';
import '../../../routine_mood/domain/routine_export.dart';
import '../../../sleep_analytics/domain/pattern_finding.dart';
import '../../domain/export_adherence.dart';
import '../../domain/period_export_stats.dart';
import '../../service/export_number_format.dart';
import '../../../../integrations/health/models/daily_recovery_snapshot.dart';
import '../../../../integrations/health/models/sleep_record.dart';

/// Bloco do card que abre uma tela de detalhe.
enum ClinicalDetail {
  sleep,
  checkIns,
  paralysis,
  focus,
  sensory,
  doses,
  medicationCheckIn,
  hrv,
  patterns,
  routine,
}

class WeeklySummaryCardPreview extends StatelessWidget {
  final GlobalKey repaintKey;
  final String patientName;
  final List<SleepRecord> sleepRecords;
  final List<MoodEntry> moodEntries;
  final List<DailyRecoverySnapshot> recoverySnapshots;
  final List<RoutineExportLine> routineLines;
  final List<DoseAdherence> doseAdherence;
  final PatternReport patterns;
  final int periodDays;

  /// Toque num bloco. Não muda nada do que o card desenha, porque ele é
  /// capturado como imagem.
  final ValueChanged<ClinicalDetail>? onOpen;

  const WeeklySummaryCardPreview({
    super.key,
    required this.repaintKey,
    required this.patientName,
    required this.sleepRecords,
    required this.moodEntries,
    this.recoverySnapshots = const [],
    this.routineLines = const [],
    this.doseAdherence = const [],
    this.patterns = PatternReport.empty,
    this.periodDays = 7,
    this.onOpen,
  });

  Widget _block(
    AppLocalizations l10n,
    ClinicalDetail detail, {
    required Widget child,
  }) {
    final open = onOpen;
    if (open == null) return child;
    return MergeSemantics(
      child: Semantics(
        button: true,
        onTapHint: l10n.clinicalDetailOpenHint,
        child: GestureDetector(
          key: ValueKey(detail),
          behavior: HitTestBehavior.opaque,
          onTap: () => open(detail),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? AppColors.textLight : AppColors.textDark;
    final muted = AppColors.mutedText(isDark);
    final border = isDark
        ? AppColors.cardBorderDark
        : AppColors.cardBorderLight;
    final card = isDark ? AppColors.cardDark : AppColors.cardLight;

    final stats = PeriodExportStats.from(
      sleepRecords: sleepRecords,
      moodEntries: moodEntries,
      recoverySnapshots: recoverySnapshots,
      routineLines: routineLines,
    );
    final avgSleep = stats.avgSleepHours;
    final deficitNights = stats.deficitNights;
    final paralyzedCount = stats.paralyzedCount;
    final focusedCount = stats.focusedCount;
    final sensoryCount = stats.sensoryCount;
    final medCount = stats.medCount;
    final avgHrv = stats.avgHrv;

    final exportable = patterns.exportable;
    final topPattern = exportable.isNotEmpty ? exportable.first : null;

    return RepaintBoundary(
      key: repaintKey,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(color: border),
          boxShadow: [
            BoxShadow(
              color: (isDark ? Colors.black : AppColors.shadow).withValues(
                alpha: isDark ? 0.28 : 0.08,
              ),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(
                  AppIcons.spa,
                  color: isDark ? AppColors.primaryLight : AppColors.primary,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.weeklyCardHeader,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isDark
                          ? AppColors.primaryLight
                          : AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.surfaceContainerDark
                        : AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(AppRadii.chip),
                  ),
                  child: Text(
                    l10n.weeklyCardLastNDays(periodDays),
                    style: TextStyle(
                      color: isDark
                          ? AppColors.primaryLight
                          : AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              patientName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: ink,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.weeklyCardSubtitle,
              style: TextStyle(color: muted, fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                const gap = 12.0;
                final tileWidth = (constraints.maxWidth - gap) / 2;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    SizedBox(
                      width: tileWidth,
                      child: _block(
                        l10n,
                        ClinicalDetail.sleep,
                        child: _MetricTile(
                          label: l10n.weeklyCardAvgSleep,
                          // Sem noite lida, a média seria um zero inventado.
                          value: sleepRecords.isEmpty
                              ? l10n.exportNoValue
                              : l10n.sleepHoursValue(
                                  formatExportHours(avgSleep, l10n.localeName),
                                ),
                          subtitle: sleepRecords.isEmpty
                              ? l10n.exportNoSleepData
                              : l10n.weeklyCardNightsUnder6h(deficitNights),
                          icon: AppIcons.sleep,
                          isDark: isDark,
                          ink: ink,
                          muted: muted,
                          border: border,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: tileWidth,
                      child: _block(
                        l10n,
                        ClinicalDetail.checkIns,
                        child: _MetricTile(
                          label: l10n.weeklyCardCheckins,
                          value: '${moodEntries.length}',
                          subtitle: l10n.weeklyCardLastNDays(periodDays),
                          icon: AppIcons.checkin,
                          isDark: isDark,
                          ink: ink,
                          muted: muted,
                          border: border,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: tileWidth,
                      child: _block(
                        l10n,
                        ClinicalDetail.paralysis,
                        child: _MetricTile(
                          label: l10n.weeklyCardParalysis,
                          value: l10n.weeklyCardReportsCount(paralyzedCount),
                          subtitle: l10n.weeklyCardStuckMoments,
                          icon: AppIcons.block,
                          isDark: isDark,
                          ink: ink,
                          muted: muted,
                          border: border,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: tileWidth,
                      child: _block(
                        l10n,
                        ClinicalDetail.focus,
                        child: _MetricTile(
                          label: l10n.weeklyCardFluidFocus,
                          value: l10n.weeklyCardReportsCount(focusedCount),
                          subtitle: l10n.weeklyCardGoodConcentration,
                          icon: AppIcons.focusTarget,
                          isDark: isDark,
                          ink: ink,
                          muted: muted,
                          border: border,
                        ),
                      ),
                    ),
                    if (sensoryCount > 0)
                      SizedBox(
                        width: tileWidth,
                        child: _block(
                          l10n,
                          ClinicalDetail.sensory,
                          child: _MetricTile(
                            label: l10n.weeklyCardSensory,
                            value: l10n.weeklyCardReportsCount(sensoryCount),
                            subtitle: l10n.weeklyCardLastNDays(periodDays),
                            icon: AppIcons.headphones,
                            isDark: isDark,
                            ink: ink,
                            muted: muted,
                            border: border,
                          ),
                        ),
                      ),
                    // Com dose registrada, o card mostra a adesão real no lugar
                    // da contagem do Check-in.
                    if (doseAdherence.isNotEmpty)
                      SizedBox(
                        width: tileWidth,
                        child: _block(
                          l10n,
                          ClinicalDetail.doses,
                          child: _MetricTile(
                            label: l10n.weeklyCardDosesTitle,
                            value: l10n.weeklyCardDosesValue(
                              doseAdherence.totalTaken,
                              doseAdherence.totalDoses,
                            ),
                            subtitle: l10n.weeklyCardLastNDays(periodDays),
                            icon: AppIcons.medication,
                            isDark: isDark,
                            ink: ink,
                            muted: muted,
                            border: border,
                          ),
                        ),
                      )
                    else if (medCount > 0)
                      SizedBox(
                        width: tileWidth,
                        child: _block(
                          l10n,
                          ClinicalDetail.medicationCheckIn,
                          child: _MetricTile(
                            label: l10n.weeklyCardMedToggle,
                            value: l10n.weeklyCardReportsCount(medCount),
                            subtitle: l10n.weeklyCardLastNDays(periodDays),
                            icon: AppIcons.medication,
                            isDark: isDark,
                            ink: ink,
                            muted: muted,
                            border: border,
                          ),
                        ),
                      ),
                    if (avgHrv != null)
                      SizedBox(
                        width: tileWidth,
                        child: _block(
                          l10n,
                          ClinicalDetail.hrv,
                          child: _MetricTile(
                            label: l10n.weeklyCardRecoveryHrv,
                            value: l10n.unitMilliseconds(
                              avgHrv.toStringAsFixed(0),
                            ),
                            subtitle: l10n.weeklyCardLastNDays(periodDays),
                            icon: AppIcons.health,
                            isDark: isDark,
                            ink: ink,
                            muted: muted,
                            border: border,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            if (topPattern != null) ...[
              const SizedBox(height: 16),
              _block(
                l10n,
                ClinicalDetail.patterns,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.surfaceContainerDark
                        : AppColors.backgroundLight,
                    borderRadius: BorderRadius.circular(AppRadii.input),
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        AppIcons.brain,
                        color: isDark
                            ? AppColors.primaryLight
                            : AppColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              patternTitle(l10n, topPattern.rule),
                              style: TextStyle(
                                color: ink,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              patternExportText(l10n, topPattern),
                              style: TextStyle(
                                color: muted,
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 4),
                            // A comparação pode cobrir mais dias que o card
                            // (docs/FASE_3.md, D4).
                            Text(
                              l10n.patternsExportPeriod(patterns.periodDays),
                              style: TextStyle(
                                color: muted,
                                fontSize: 12,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (routineLines.isNotEmpty) ...[
              const SizedBox(height: 16),
              _block(
                l10n,
                ClinicalDetail.routine,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.exportRoutineHeading,
                      style: TextStyle(
                        color: ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.exportRoutineCount(routineLines.length),
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                    const SizedBox(height: 6),
                    for (final line in routineLines.take(8))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          l10n.homeRoutineSnapshotLine(
                            DateFormat(
                              'dd/MM HH:mm',
                              l10n.localeName,
                            ).format(line.savedAt),
                            line.anchor.isEmpty
                                ? l10n.exportRoutineAnchorEmpty
                                : line.anchor,
                          ),
                          style: TextStyle(
                            color: ink,
                            fontSize: 13,
                            height: 1.3,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    l10n.weeklyCardSyncedFooter,
                    style: TextStyle(color: muted, fontSize: 12, height: 1.35),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.primary.withValues(alpha: 0.16)
                        : AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(AppRadii.chip),
                  ),
                  child: Text(
                    l10n.weeklyCardPersonalUse,
                    style: TextStyle(
                      color: isDark
                          ? AppColors.primaryLight
                          : AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.isDark,
    required this.ink,
    required this.muted,
    required this.border,
  });

  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final bool isDark;
  final Color ink;
  final Color muted;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.surfaceContainerDark
            : AppColors.backgroundLight,
        borderRadius: BorderRadius.circular(AppRadii.input),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: isDark ? AppColors.primaryLight : AppColors.primary,
            size: 18,
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              color: ink,
              fontWeight: FontWeight.w700,
              fontSize: 18,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: ink,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(color: muted, fontSize: 12, height: 1.3),
          ),
        ],
      ),
    );
  }
}
