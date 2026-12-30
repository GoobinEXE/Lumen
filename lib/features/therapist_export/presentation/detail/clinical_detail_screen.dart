import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../../core/localization/locale_provider.dart';
import '../../../../core/providers.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/time/lumen_day_store.dart';
import '../../../../core/widgets/async_placeholders.dart';
import '../../../../core/widgets/glass_app_bar.dart';
import '../../../../core/widgets/glass_choice_chip.dart';
import '../../../../core/widgets/glass_nav_bar.dart';
import '../../../../integrations/health/health_app_source.dart';
import '../../../medications/presentation/providers/medication_providers.dart';
import '../../../routine_mood/presentation/routine_providers.dart';
import '../../../sleep_analytics/presentation/pattern_providers.dart';
import '../../domain/period_detail.dart';
import '../clinical_period_providers.dart';
import '../widgets/weekly_summary_card_preview.dart';
import 'check_in_details.dart';
import 'detail_parts.dart';
import 'health_details.dart';
import 'record_details.dart';

/// Empilha o detalhe de um bloco do card na pilha da Pasta clínica.
void openClinicalDetail(BuildContext context, ClinicalDetail detail) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ClinicalDetailScreen(detail: detail),
    ),
  );
}

String clinicalDetailTitle(AppLocalizations l10n, ClinicalDetail detail) =>
    switch (detail) {
      ClinicalDetail.sleep => l10n.clinicalDetailSleepTitle,
      ClinicalDetail.checkIns => l10n.weeklyCardCheckins,
      ClinicalDetail.paralysis => l10n.weeklyCardParalysis,
      ClinicalDetail.focus => l10n.weeklyCardFluidFocus,
      ClinicalDetail.sensory => l10n.weeklyCardSensory,
      ClinicalDetail.doses => l10n.exportDosesHeading,
      ClinicalDetail.medicationCheckIn => l10n.weeklyCardMedToggle,
      ClinicalDetail.hrv => l10n.clinicalDetailHrvTitle,
      ClinicalDetail.patterns => l10n.patternsScreenTitle,
      ClinicalDetail.routine => l10n.exportRoutineHeading,
    };

/// Detalhe de um bloco da prévia: gráfico, tabela e os dias do período. Usa
/// os mesmos registros do card ([clinicalPeriodDataProvider]).
class ClinicalDetailScreen extends ConsumerWidget {
  const ClinicalDetailScreen({super.key, required this.detail});

  final ClinicalDetail detail;

  /// Leitura de que este detalhe depende.
  AsyncValue<Object?> _source(WidgetRef ref, int period) => switch (detail) {
    ClinicalDetail.sleep => ref.watch(exportSleepHistoryProvider(period)),
    ClinicalDetail.hrv => ref.watch(exportRecoveryHistoryProvider(period)),
    ClinicalDetail.patterns => ref.watch(exportPatternReportProvider(period)),
    ClinicalDetail.doses => ref.watch(medicationLogsHistoryProvider),
    ClinicalDetail.routine => ref.watch(recentRoutineSnapshotsProvider),
    ClinicalDetail.checkIns ||
    ClinicalDetail.paralysis ||
    ClinicalDetail.focus ||
    ClinicalDetail.sensory ||
    ClinicalDetail.medicationCheckIn => ref.watch(moodEntriesProvider),
  };

  Future<void> _reload(WidgetRef ref) async {
    switch (detail) {
      case ClinicalDetail.sleep:
        ref.invalidate(sleepHistoryProvider);
      case ClinicalDetail.hrv:
        ref.invalidate(recoveryHistoryProvider);
      case ClinicalDetail.patterns:
        ref.invalidate(patternHealthProvider);
        ref.invalidate(sleepHistoryProvider);
        ref.invalidate(recoveryHistoryProvider);
      case ClinicalDetail.doses:
        ref.invalidate(medicationLogsHistoryProvider);
      case ClinicalDetail.routine:
        ref.invalidate(recentRoutineSnapshotsProvider);
      case ClinicalDetail.checkIns:
      case ClinicalDetail.paralysis:
      case ClinicalDetail.focus:
      case ClinicalDetail.sensory:
      case ClinicalDetail.medicationCheckIn:
        await ref.read(moodEntriesProvider.notifier).loadEntries();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = ref.watch(appLocalizationsProvider);
    final period = ref.watch(clinicalPeriodDaysProvider);
    final source = _source(ref, period);

    return GlassScaffold(
      appBar: GlassAppBar(title: Text(clinicalDetailTitle(l10n, detail))),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenH,
              AppSpacing.screenV,
              AppSpacing.screenH,
              AppSpacing.section,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.clinicalPeriodLabel,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final days in clinicalPeriodChoices)
                        GlassChoiceChip(
                          label: l10n.clinicalPeriodDays(days),
                          selected: days == period,
                          onTap: () =>
                              ref
                                      .read(clinicalPeriodDaysProvider.notifier)
                                      .state =
                                  days,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screenH,
              0,
              AppSpacing.screenH,
              GlassNavBar.reservedBottom(context),
            ),
            sliver: SliverMainAxisGroup(
              slivers: source.hasValue
                  ? _body(context, ref, l10n, period)
                  : [
                      SliverToBoxAdapter(
                        child: source.hasError && !source.isLoading
                            ? DetailMessage(
                                text: l10n.patternsLoadError,
                                action: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor:
                                        theme.colorScheme.onSurface,
                                  ),
                                  onPressed: () => _reload(ref),
                                  child: Text(l10n.patternsRetry),
                                ),
                              )
                            : const FormSkeleton(),
                      ),
                    ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _body(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    int period,
  ) {
    final data = ref.watch(clinicalPeriodDataProvider(period));
    final hideNotes = ref.watch(hideIntimateNotesProvider);
    final today = ref.watch(lumenTodayProvider);
    List<DateTime> axis(Iterable<DateTime> dataDays) =>
        periodAxisDays(today: today, periodDays: period, dataDays: dataDays);
    List<Widget> empty(String text) => [
      SliverToBoxAdapter(
        child: DetailMessage(
          text: [
            text,
            if (period < clinicalPeriodChoices.last) l10n.patternsEmptyLonger,
          ].join(' '),
        ),
      ),
    ];
    List<Widget> moments(MomentKind kind) {
      if (data.checkIns.isEmpty) return empty(l10n.clinicalDetailEmptyCheckIns);
      if (!data.checkIns.any(kind.matches)) {
        return empty(l10n.clinicalDetailEmptyMoments);
      }
      return momentsDetail(
        context,
        l10n: l10n,
        kind: kind,
        checkIns: data.checkIns,
        days: axis(data.checkIns.map((e) => e.day)),
        hideNotes: hideNotes,
      );
    }

    switch (detail) {
      case ClinicalDetail.sleep:
        if (data.sleep.isEmpty) return empty(l10n.clinicalDetailEmptySleep);
        return sleepDetail(
          context,
          l10n: l10n,
          records: data.sleep,
          stats: data.stats,
          days: axis(data.sleep.map((r) => r.date)),
        );
      case ClinicalDetail.checkIns:
        if (data.checkIns.isEmpty) {
          return empty(l10n.clinicalDetailEmptyCheckIns);
        }
        return checkInsDetail(
          l10n: l10n,
          checkIns: data.checkIns,
          days: axis(data.checkIns.map((e) => e.day)),
          hideNotes: hideNotes,
          color: detailAccent(Theme.of(context).brightness == Brightness.dark),
        );
      case ClinicalDetail.paralysis:
        return moments(MomentKind.paralyzed);
      case ClinicalDetail.focus:
        return moments(MomentKind.focused);
      case ClinicalDetail.sensory:
        return moments(MomentKind.sensory);
      case ClinicalDetail.medicationCheckIn:
        return moments(MomentKind.medication);
      case ClinicalDetail.doses:
        if (data.doseAdherence.isEmpty) {
          return empty(l10n.clinicalDetailEmptyDoses);
        }
        final clock = ref.watch(lumenDayClockProvider);
        return dosesDetail(
          context,
          l10n: l10n,
          adherence: data.doseAdherence,
          logs: data.doseLogs,
          clock: clock,
          days: axis(data.doseLogs.map((log) => doseDay(log, clock))),
        );
      case ClinicalDetail.hrv:
        final readings = [
          for (final r in data.recovery)
            if (r.hrvMs != null || r.restingHeartRate != null) r,
        ];
        if (readings.isEmpty) return empty(l10n.clinicalDetailEmptyHrv);
        final active = ref
            .watch(healthSourceStatusProvider)
            .valueOrNull
            ?.active;
        return hrvDetail(
          l10n: l10n,
          readings: readings,
          stats: data.stats,
          days: axis(readings.map((r) => r.date)),
          // Mesma regra da Bateria mental: SDNN no iPhone, RMSSD no Android.
          hrvLabel: active != null && active != HealthAppSource.appleHealthKit
              ? l10n.batteryHrvRmssdLabel
              : l10n.batteryHrvSdnnLabel,
        );
      case ClinicalDetail.patterns:
        final report = ref
            .watch(exportPatternReportProvider(period))
            .valueOrNull;
        if (report == null || report.exportable.isEmpty) {
          return empty(l10n.clinicalDetailEmptyPatterns);
        }
        return patternsDetail(l10n: l10n, report: report);
      case ClinicalDetail.routine:
        if (data.routineSnapshots.isEmpty) {
          return empty(l10n.clinicalDetailEmptyRoutine);
        }
        return routineDetail(
          l10n: l10n,
          languageCode: ref.watch(activeLocaleProvider).languageCode,
          data: data,
          hideNotes: hideNotes,
        );
    }
  }
}
