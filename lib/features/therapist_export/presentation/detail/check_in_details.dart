import 'package:flutter/material.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../../core/localization/l10n_labels.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../routine_mood/domain/mood_entry.dart';
import '../../domain/period_detail.dart';
import 'day_charts.dart';
import 'detail_parts.dart';

/// Check-ins: quantos por dia, humor, energia e a lista.
List<Widget> checkInsDetail({
  required AppLocalizations l10n,
  required List<MoodEntry> checkIns,
  required List<DateTime> days,
  required bool hideNotes,
  required Color color,
}) {
  final byDay = {
    for (final d in momentsByDay(
      days: days,
      entries: checkIns,
      matches: (_) => true,
    ))
      d.day: d,
  };
  final total = checkIns.length;
  final daysWith = byDay.values.where((d) => d.checkIns > 0).length;
  Widget row(String label, int count) => CountBarRow(
    label: label,
    value: l10n.weeklyCardDosesValue(count, total),
    fraction: count / total,
  );

  return [
    SliverToBoxAdapter(
      child: DetailStats(
        stats: [
          (l10n.weeklyCardCheckins, '$total'),
          (
            l10n.clinicalDetailDaysLabel,
            l10n.clinicalDetailDaysCount(daysWith),
          ),
        ],
      ),
    ),
    SliverToBoxAdapter(
      child: DetailCard(
        title: l10n.clinicalDetailCheckInsByDay,
        children: [
          DayBars(
            l10n: l10n,
            title: l10n.clinicalDetailCheckInsByDay,
            days: days,
            values: [
              for (final d in days)
                byDay[d]!.checkIns == 0 ? null : [byDay[d]!.count.toDouble()],
            ],
            colors: [color],
            describe: (d) =>
                l10n.clinicalDetailCheckInsCount(byDay[d]?.checkIns ?? 0),
          ),
        ],
      ),
    ),
    SliverToBoxAdapter(
      child: DetailCard(
        title: l10n.clinicalDetailMood,
        children: [
          for (final e in valenceDistribution(checkIns).entries)
            row(checkInValenceLabel(l10n, e.key), e.value),
        ],
      ),
    ),
    SliverToBoxAdapter(
      child: DetailCard(
        title: l10n.energyBatteryState,
        children: [
          for (final e in energyDistribution(checkIns).entries)
            row(e.key.label(l10n), e.value),
        ],
      ),
    ),
    ..._entries(l10n, l10n.weeklyCardCheckins, checkIns, hideNotes),
  ];
}

String dayPartLabel(AppLocalizations l10n, DayPart part) => switch (part) {
  DayPart.morning => l10n.clinicalDetailPartMorning,
  DayPart.afternoon => l10n.clinicalDetailPartAfternoon,
  DayPart.evening => l10n.clinicalDetailPartEvening,
  DayPart.lateNight => l10n.clinicalDetailPartLateNight,
  DayPart.wholeDay => l10n.clinicalDetailPartWholeDay,
};

/// Travou, Bom foco, Sobrecarga e Remédio no check-in: em que dias e em que
/// parte do dia aconteceram, sobre o total de check-ins.
List<Widget> momentsDetail(
  BuildContext context, {
  required AppLocalizations l10n,
  required MomentKind kind,
  required List<MoodEntry> checkIns,
  required List<DateTime> days,
  required bool hideNotes,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final color = detailAccent(isDark);
  final faint = AppColors.mutedText(isDark).withValues(alpha: 0.55);
  final hits = checkIns.where(kind.matches).toList();
  List<DayMoments> group(bool Function(MoodEntry e) matches) =>
      momentsByDay(days: days, entries: checkIns, matches: matches);
  final ofKind = group(kind.matches);
  final all = group((_) => true);
  final byDay = {for (final d in ofKind) d.day: d};
  final hasClosing = checkIns.any((e) => e.isDayClosing);
  final parts = [
    for (final part in DayPart.values)
      if (part != DayPart.wholeDay || hasClosing) part,
  ];

  String describe(DateTime day) {
    final d = byDay[day];
    if (d == null || d.checkIns == 0) return l10n.clinicalDetailNoCheckIn;
    return l10n.clinicalDetailOfCheckIns(d.count, d.checkIns);
  }

  String describeParts(DateTime day) {
    final d = byDay[day];
    if (d == null || d.count == 0) return describe(day);
    return [
      describe(day),
      for (final part in parts)
        if ((d.byPart[part] ?? 0) > 0)
          '${dayPartLabel(l10n, part)}: ${d.byPart[part]}',
    ].join(' · ');
  }

  return [
    SliverToBoxAdapter(
      child: DetailStats(
        stats: [
          (l10n.clinicalDetailCountLabel, '${hits.length}'),
          (
            l10n.clinicalDetailShareLabel,
            l10n.clinicalDetailPercent(
              (hits.length * 100 / checkIns.length).round(),
            ),
          ),
          (
            l10n.clinicalDetailDaysLabel,
            l10n.clinicalDetailDaysCount(
              ofKind.where((d) => d.count > 0).length,
            ),
          ),
        ],
        note: l10n.clinicalDetailOfCheckIns(hits.length, checkIns.length),
      ),
    ),
    SliverToBoxAdapter(
      child: DetailCard(
        title: l10n.clinicalDetailByDay,
        children: [
          DayBars(
            l10n: l10n,
            title: l10n.clinicalDetailByDay,
            days: days,
            values: [
              for (final d in ofKind)
                d.checkIns == 0 ? null : [d.count.toDouble()],
            ],
            colors: [color],
            describe: describe,
          ),
        ],
      ),
    ),
    SliverToBoxAdapter(
      child: DetailCard(
        title: l10n.clinicalDetailByPart,
        children: [
          DayGrid(
            l10n: l10n,
            title: l10n.clinicalDetailByPart,
            days: days,
            describe: describeParts,
            rows: [
              for (final part in parts)
                (
                  label: dayPartLabel(l10n, part),
                  cells: [
                    for (var i = 0; i < days.length; i++)
                      if ((ofKind[i].byPart[part] ?? 0) > 0)
                        (
                          color: color,
                          mark: DetailMark.solid,
                          count: ofKind[i].byPart[part]!,
                        )
                      else if ((all[i].byPart[part] ?? 0) > 0)
                        (color: faint, mark: DetailMark.outline, count: 0)
                      else
                        null,
                  ],
                ),
            ],
          ),
          DetailLegend(
            items: [
              (color, DetailMark.solid, l10n.clinicalDetailLegendHit),
              (faint, DetailMark.outline, l10n.clinicalDetailLegendOther),
            ],
            note: [
              l10n.clinicalDetailLegendBlank,
              if (hasClosing) l10n.clinicalDetailPartNote,
            ].join('. '),
          ),
        ],
      ),
    ),
    ..._entries(l10n, l10n.clinicalDetailMoments, hits, hideNotes),
  ];
}

/// Lista de check-ins, do mais recente para o mais antigo.
List<Widget> _entries(
  AppLocalizations l10n,
  String title,
  List<MoodEntry> entries,
  bool hideNotes,
) {
  final sorted = [...entries]
    ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  final hasNotes = entries.any((e) => (e.note ?? '').trim().isNotEmpty);
  return [
    DetailListSliver(
      title: title,
      itemCount: sorted.length,
      itemBuilder: (context, i) {
        final e = sorted[i];
        final note = e.note?.trim() ?? '';
        return DayLink(
          l10n: l10n,
          day: e.day,
          title:
              '${detailDayLabel(l10n, e.timestamp)} · '
              '${detailTimeLabel(l10n, e.timestamp)}',
          lines: [
            [
              if (e.isDayClosing) l10n.dayClosingLabel,
              e.valenceLabel(l10n),
              e.focus.label(l10n),
              '${l10n.energyBatteryState}: ${e.energy.label(l10n)}',
              if (e.sensoryOverload) l10n.weeklyCardSensory,
            ].join(' · '),
            if (!hideNotes && note.isNotEmpty) l10n.dayDigestNoteLabel(note),
          ],
        );
      },
    ),
    if (hideNotes && hasNotes) detailNotesHidden(l10n),
  ];
}

Widget detailNotesHidden(AppLocalizations l10n) => SliverToBoxAdapter(
  child: DetailMessage(text: l10n.clinicalDetailNotesHidden),
);
