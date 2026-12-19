import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/widgets/glass_chip.dart';
import 'day_digest_providers.dart';
import 'day_timeline_providers.dart';
import 'day_digest_sheet.dart';
import '../../../core/widgets/glass_app_bar.dart';
import '../../../core/widgets/glass_nav_bar.dart';
import '../../../core/time/lumen_day_store.dart';

class RoutineCalendarScreen extends ConsumerStatefulWidget {
  const RoutineCalendarScreen({super.key});

  @override
  ConsumerState<RoutineCalendarScreen> createState() =>
      _RoutineCalendarScreenState();
}

class _RoutineCalendarScreenState extends ConsumerState<RoutineCalendarScreen> {
  late DateTime _month;
  late DateTime _weekStart;
  bool _weekView = false;

  @override
  void initState() {
    super.initState();
    final now = ref.read(lumenTodayProvider);
    _month = DateTime(now.year, now.month);
    _weekStart = DateTime(now.year, now.month, now.day);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Semana começa no dia que o idioma usa (domingo ou segunda).
    final first = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    final day = ref.read(lumenTodayProvider);
    final back = (day.weekday % 7 - first + 7) % 7;
    if (!_weekMoved) _weekStart = day.subtract(Duration(days: back));
  }

  bool _weekMoved = false;

  void _shiftMonth(int delta) {
    setState(() {
      if (_weekView) {
        _weekMoved = true;
        _weekStart = DateTime(
          _weekStart.year,
          _weekStart.month,
          _weekStart.day + 7 * delta,
        );
      } else {
        _month = DateTime(_month.year, _month.month + delta);
      }
    });
  }

  Future<void> _openDay(DateTime day) => showDayDigestSheet(context, day);

  @override
  Widget build(BuildContext context) {
    final l10n = ref.watch(appLocalizationsProvider);
    final locale = l10n.localeName;
    final marked = ref.watch(markedHistoryDaysProvider).value ?? const {};
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final weekEnd = DateTime(
      _weekStart.year,
      _weekStart.month,
      _weekStart.day + 6,
    );
    final monthLabel = _weekView
        ? '${DateFormat.MMMd(locale).format(_weekStart)} – '
              '${DateFormat.MMMd(locale).format(weekEnd)}'
        : DateFormat.yMMMM(locale).format(_month);
    final title = monthLabel.isEmpty
        ? monthLabel
        : monthLabel[0].toUpperCase() + monthLabel.substring(1);

    return PopScope(
      canPop: true,
      child: GlassScaffold(
        appBar: GlassAppBar(title: Text(l10n.routineCalendarTitle)),
        body: ListView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            AppSpacing.screenV,
            AppSpacing.screenH,
            GlassNavBar.reservedBottom(context),
          ),
          children: [
            Wrap(
              spacing: 8,
              children: [
                GlassChip(
                  label: l10n.calendarMonthView,
                  selected: !_weekView,
                  onTap: () => setState(() => _weekView = false),
                ),
                GlassChip(
                  label: l10n.calendarWeekView,
                  selected: _weekView,
                  onTap: () => setState(() => _weekView = true),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton(
                  tooltip: l10n.routineCalendarPrevious,
                  onPressed: () => _shiftMonth(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: l10n.routineCalendarNext,
                  onPressed: () => _shiftMonth(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_weekView)
              _WeekList(
                start: _weekStart,
                marked: marked,
                localeName: locale,
                isDark: isDark,
                onDay: _openDay,
              )
            else
              _MonthGrid(
                month: _month,
                today: ref.watch(lumenTodayProvider),
                marked: marked,
                localeName: locale,
                isDark: isDark,
                onDay: _openDay,
              ),
          ],
        ),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.today,
    required this.marked,
    required this.localeName,
    required this.isDark,
    required this.onDay,
  });

  final DateTime month;

  /// Dia da pessoa de agora (vira no sono).
  final DateTime today;
  final Set<DateTime> marked;
  final String localeName;
  final bool isDark;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month);
    final days = DateTime(month.year, month.month + 1, 0).day;
    final start = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    final firstSunday0 = first.weekday % 7;
    final leading = (firstSunday0 - start + 7) % 7;
    final todayDay = today;
    final labels = List<String>.generate(7, (index) {
      final weekday = DateTime(2024, 1, 7 + ((start + index) % 7));
      return DateFormat.E(localeName).format(weekday);
    });

    return Column(
      children: [
        Row(
          children: [
            for (final label in labels)
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          // Sem isso a grade soma o recuo de sistema do MediaQuery.
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: leading + days,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
          ),
          itemBuilder: (context, index) {
            if (index < leading) return const SizedBox.shrink();
            final day = DateTime(month.year, month.month, index - leading + 1);
            final hasSaved = marked.contains(day);
            final isToday = day == todayDay;
            final ink = isDark ? AppColors.textLight : AppColors.textDark;
            return InkWell(
              onTap: () => onDay(day),
              customBorder: const CircleBorder(),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${day.day}',
                    style: TextStyle(
                      color: isToday ? AppColors.primary : ink,
                      fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: hasSaved ? AppColors.primary : Colors.transparent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Semana (CAL02): um dia por linha, com o ponto de registro e os
/// compromissos do aparelho daquele dia.
class _WeekList extends ConsumerWidget {
  const _WeekList({
    required this.start,
    required this.marked,
    required this.localeName,
    required this.isDark,
    required this.onDay,
  });

  final DateTime start;
  final Set<DateTime> marked;
  final String localeName;
  final bool isDark;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = ref.watch(appLocalizationsProvider);
    final events =
        ref.watch(deviceEventsProvider((start, 7))).valueOrNull ?? const [];
    final muted = AppColors.mutedText(isDark);
    final todayDay = ref.watch(lumenTodayProvider);
    final hm = DateFormat.Hm(localeName);

    return Column(
      children: [
        for (var i = 0; i < 7; i++)
          Builder(
            builder: (context) {
              final day = DateTime(start.year, start.month, start.day + i);
              final next = DateTime(day.year, day.month, day.day + 1);
              final dayEvents = [
                for (final e in events)
                  if (e.start.isBefore(next) && e.end.isAfter(day)) e,
              ];
              final label = DateFormat.MMMEd(localeName).format(day);
              final isToday = day == todayDay;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassSurface(
                  onTap: () => onDay(day),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label[0].toUpperCase() + label.substring(1),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: isToday ? AppColors.primary : null,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              marked.contains(day)
                                  ? l10n.calendarWeekHasRecord
                                  : l10n.calendarWeekNoRecord,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: muted,
                              ),
                            ),
                            for (final e in dayEvents.take(3))
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  e.allDay
                                      ? e.title
                                      : '${hm.format(e.start)} ${e.title}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                            if (dayEvents.length > 3)
                              Text(
                                l10n.calendarWeekMoreEvents(
                                  dayEvents.length - 3,
                                ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (marked.contains(day))
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(top: 6, left: 8),
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
