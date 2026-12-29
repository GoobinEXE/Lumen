import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/time/civil_day.dart';
import '../../../../core/time/lumen_day.dart';
import '../../../medications/domain/medication_log.dart';
import '../../../routine_mood/domain/routine_export.dart';
import '../../domain/export_adherence.dart';
import '../../domain/period_detail.dart';
import '../../service/dose_adherence_copy.dart';
import '../../service/routine_export_copy.dart';
import '../clinical_period_providers.dart';
import 'check_in_details.dart';
import 'day_charts.dart';
import 'detail_parts.dart';

String _statusLabel(AppLocalizations l10n, DoseStatus status) =>
    switch (status) {
      DoseStatus.taken => l10n.clinicalDetailDoseTaken,
      DoseStatus.skipped => l10n.clinicalDetailDoseSkipped,
      DoseStatus.unmarked => l10n.clinicalDetailDoseUnmarked,
    };

/// Doses: contagem e grade por remédio, e o horário marcado ao lado do
/// tomado. Nenhum estado usa cor de alerta.
List<Widget> dosesDetail(
  BuildContext context, {
  required AppLocalizations l10n,
  required List<DoseAdherence> adherence,
  required List<MedicationLog> logs,
  required LumenDayClock clock,
  required List<DateTime> days,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final accent = detailAccent(isDark);
  final muted = AppColors.mutedText(isDark);
  ({Color color, DetailMark mark}) look(DoseStatus status) => switch (status) {
    DoseStatus.taken => (color: accent, mark: DetailMark.solid),
    DoseStatus.skipped => (color: muted, mark: DetailMark.half),
    DoseStatus.unmarked => (color: muted, mark: DetailMark.outline),
  };
  final byMedication = dosesByMedication(
    adherence: adherence,
    logs: logs,
    clock: clock,
  );
  final sorted = [...logs]
    ..sort((a, b) => b.scheduledTime.compareTo(a.scheduledTime));
  final names = {
    for (final dose in adherence) dose.medicationId: dose.medicationName,
  };
  String slotLabel(int minutes) =>
      detailTimeLabel(l10n, DateTime(2000, 1, 1, minutes ~/ 60, minutes % 60));
  String takenAt(MedicationLog log) {
    final taken = log.takenAt!;
    final time = detailTimeLabel(l10n, taken);
    // Tomada em outro dia: a hora sozinha enganaria.
    return isSameCivilDay(taken, log.scheduledTime)
        ? time
        : '${DateFormat.Md(l10n.localeName).format(taken)} $time';
  }

  return [
    SliverToBoxAdapter(
      child: DetailStats(
        stats: [
          (
            l10n.weeklyCardDosesTitle,
            l10n.weeklyCardDosesValue(
              adherence.totalTaken,
              adherence.totalDoses,
            ),
          ),
        ],
      ),
    ),
    for (final med in byMedication)
      SliverToBoxAdapter(
        child: DetailCard(
          title: med.adherence.medicationName,
          children: [
            Text(describeDoseAdherence(l10n, med.adherence)),
            const SizedBox(height: 12),
            DayGrid(
              l10n: l10n,
              title:
                  '${med.adherence.medicationName}, '
                  '${l10n.clinicalDetailDosesOfMed}',
              days: days,
              rows: [
                for (final slot in med.slots)
                  (
                    label: slotLabel(slot.minutes),
                    cells: [
                      for (final day in days)
                        switch (slot.byDay[day]) {
                          null => null,
                          final status => (
                            color: look(status).color,
                            mark: look(status).mark,
                            count: 1,
                          ),
                        },
                    ],
                  ),
              ],
              describe: (day) {
                final parts = [
                  for (final slot in med.slots)
                    if (slot.byDay[day] case final status?)
                      '${slotLabel(slot.minutes)}: '
                          '${_statusLabel(l10n, status)}',
                ];
                return parts.isEmpty
                    ? l10n.clinicalDetailNoDose
                    : parts.join(' · ');
              },
            ),
            DetailLegend(
              items: [
                for (final status in DoseStatus.values)
                  (
                    look(status).color,
                    look(status).mark,
                    _statusLabel(l10n, status),
                  ),
              ],
              note: l10n.clinicalDetailLegendBlankDose,
            ),
          ],
        ),
      ),
    DetailListSliver(
      title: l10n.clinicalDetailDoseList,
      itemCount: sorted.length,
      itemBuilder: (context, i) {
        final log = sorted[i];
        final status = doseStatusOf(log);
        return DayLink(
          l10n: l10n,
          day: doseDay(log, clock),
          title:
              '${detailDayLabel(l10n, log.scheduledTime)} · '
              '${names[log.medicationId] ?? log.medicationName}',
          lines: [
            [
              l10n.clinicalDetailDoseScheduled(
                detailTimeLabel(l10n, log.scheduledTime),
              ),
              status == DoseStatus.taken
                  ? l10n.clinicalDetailDoseTakenAt(takenAt(log))
                  : _statusLabel(l10n, status),
            ].join(' · '),
          ],
        );
      },
    ),
  ];
}

/// Todas as linhas da rotina do período; o card mostra só as oito primeiras.
List<Widget> routineDetail({
  required AppLocalizations l10n,
  required String languageCode,
  required ClinicalPeriodData data,
  required bool hideNotes,
}) {
  final snapshots = [...data.routineSnapshots]
    ..sort((a, b) => b.savedAt.compareTo(a.savedAt));
  final hasNotes = snapshots.any(
    (s) =>
        s.eveningReflection.trim().isNotEmpty ||
        (s.therapistNotes ?? '').trim().isNotEmpty,
  );
  final dateFormat = DateFormat.MMMEd(l10n.localeName);
  final timeFormat = DateFormat.Hm(l10n.localeName);

  return [
    DetailListSliver(
      title: l10n.exportRoutineCount(snapshots.length),
      itemCount: snapshots.length,
      itemBuilder: (context, i) {
        final snapshot = snapshots[i];
        // Um por um, para a linha guardar o dia do Lumen do registro.
        final line = routineExportLines(
          snapshots: [snapshot],
          now: data.now,
          periodDays: data.periodDays,
          hideIntimateNotes: hideNotes,
        ).single;
        final described = describeRoutineExportLine(
          l10n: l10n,
          line: line,
          dateFormat: dateFormat,
          timeFormat: timeFormat,
          languageCode: languageCode,
        );
        return DayLink(
          l10n: l10n,
          day: snapshot.day,
          title: described.first,
          lines: described.skip(1).toList(),
        );
      },
    ),
    if (hideNotes && hasNotes) detailNotesHidden(l10n),
  ];
}
