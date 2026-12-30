import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../app/lumen_shell.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/time/civil_day.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../../core/widgets/async_placeholders.dart';
import '../../../core/widgets/glass_app_bar.dart';
import '../../../core/widgets/glass_choice_chip.dart';
import '../../../core/widgets/glass_icon_button.dart';
import '../../../core/widgets/glass_nav_bar.dart';
import '../../routine_mood/domain/mood_entry.dart';
import '../../sleep_analytics/presentation/pattern_providers.dart';
import '../domain/energy_filter.dart';
import '../domain/energy_period.dart';
import '../domain/energy_report.dart';
import '../domain/energy_view.dart';
import 'energy_check_in_sheet.dart';
import 'energy_main_chart.dart';
import 'energy_modules.dart';
import 'energy_providers.dart';
import 'energy_sheets.dart';
import 'energy_style.dart';

/// Energia e foco: o gráfico de um dia, semana, mês ou intervalo, com filtros
/// e blocos que a pessoa organiza. Fica na pilha do Início.
class EnergyFocusScreen extends ConsumerStatefulWidget {
  const EnergyFocusScreen({super.key});

  @override
  ConsumerState<EnergyFocusScreen> createState() => _EnergyFocusScreenState();
}

class _EnergyFocusScreenState extends ConsumerState<EnergyFocusScreen> {
  static const _listPage = 10;

  EnergyPeriod? _period;
  int _listed = _listPage;

  // O relatório só é refeito quando muda o que entra nele.
  EnergyReport? _report;
  (List<MoodEntry>, EnergyPeriod, EnergyFilter)? _reportInputs;

  /// 1 (segunda) a 7 (domingo), pelo idioma do aparelho.
  int get _firstWeekday {
    final index = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    return index == 0 ? DateTime.sunday : index;
  }

  EnergyReport _reportFor(
    List<MoodEntry> entries,
    EnergyPeriod period,
    EnergyFilter filter,
  ) {
    final inputs = (entries, period, filter);
    final cached = _report;
    if (cached != null && _reportInputs == inputs) return cached;
    _reportInputs = inputs;
    return _report = EnergyReport.build(
      period: period,
      checkIns: entries,
      filter: filter,
    );
  }

  void _show(EnergyPeriod period) {
    setState(() {
      _period = period;
      _listed = _listPage;
    });
    ref
        .read(energyViewProvider.notifier)
        .save(ref.read(energyViewProvider).withPeriod(period));
  }

  Future<void> _selectKind(EnergyPeriodKind kind, EnergyPeriod current) async {
    final today = ref.read(lumenTodayProvider);
    // Troca de tipo sem sair da data que está na tela.
    final anchor = current.contains(today) ? today : current.end;
    switch (kind) {
      case EnergyPeriodKind.day:
        _show(EnergyPeriod.day(anchor));
      case EnergyPeriodKind.week:
        _show(EnergyPeriod.week(anchor, firstWeekday: _firstWeekday));
      case EnergyPeriodKind.month:
        _show(EnergyPeriod.month(anchor));
      case EnergyPeriodKind.custom:
        await _pickRange(current, today);
    }
  }

  Future<void> _pickRange(EnergyPeriod current, DateTime today) async {
    final l10n = ref.read(appLocalizationsProvider);
    final first = DateTime(today.year - 10);
    final end = current.end.isAfter(today) ? today : current.end;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: today,
      currentDate: today,
      initialDateRange: current.start.isBefore(first)
          ? null
          : DateTimeRange(start: current.start, end: end),
      helpText: l10n.energyFocusCustomHelp(EnergyPeriod.maxCustomDays),
      // Com o começo marcado, só os dias que cabem no limite ficam livres.
      selectableDayPredicate: (day, start, end) =>
          start == null ||
          end != null ||
          civilDaysBetween(start, day) < EnergyPeriod.maxCustomDays,
    );
    if (picked == null || !mounted) return;
    _show(EnergyPeriod.custom(picked.start, picked.end));
  }

  Future<void> _reload(int sleepWindow) async {
    ref.invalidate(patternHealthProvider);
    ref.invalidate(sleepHistoryProvider);
    ref.invalidate(recoveryHistoryProvider);
    await ref.read(moodEntriesProvider.notifier).loadEntries();
    try {
      await ref.read(patternHealthProvider(sleepWindow).future);
    } catch (_) {
      // O bloco de sono mostra o erro; os check-ins continuam na tela.
    }
  }

  void _openCheckIn(MoodEntry entry) =>
      showEnergyCheckInSheet(context, entry: entry);

  @override
  Widget build(BuildContext context) {
    final l10n = ref.watch(appLocalizationsProvider);
    final today = ref.watch(lumenTodayProvider);
    final view = ref.watch(energyViewProvider);
    final filter = ref.watch(energyFilterProvider);
    final entriesAsync = ref.watch(moodEntriesProvider);
    final entries = entriesAsync.valueOrNull;
    final period = _period ??= view.periodFor(
      today,
      firstWeekday: _firstWeekday,
    );
    final report = _reportFor(entries ?? const [], period, filter);
    final sleepWindow = sleepWindowFor(period.start, today);
    final sleepAsync = ref.watch(energySleepProvider(sleepWindow));
    final sleep = sleepAsync.valueOrNull ?? const [];
    final sleepHours = sleepHoursByDay(sleep);

    Widget body;
    if (entries == null) {
      body = SliverToBoxAdapter(
        child: entriesAsync.hasError
            ? _MessageCard(
                text: l10n.energyFocusLoadError,
                action: l10n.patternsRetry,
                onAction: () =>
                    ref.read(moodEntriesProvider.notifier).loadEntries(),
              )
            : const SlotSkeleton(height: 240, bars: 4),
      );
    } else if (report.all.isEmpty) {
      body = SliverToBoxAdapter(
        child: entries.every((entry) => entry.isDayClosing)
            ? _MessageCard(
                text: l10n.energyFocusEmptyAll,
                action: l10n.homeGoToCheckIn,
                onAction: () => openRoutineScreen(context),
              )
            : report.totalInPeriod == 0
            ? _MessageCard(text: l10n.energyFocusEmptyPeriod)
            : _MessageCard(
                text: l10n.energyFocusEmptyFilter,
                action: l10n.energyFocusClear,
                onAction: _clearFilters,
              ),
      );
    } else {
      body = SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: EnergyMainChart(
              report: report,
              filter: filter,
              today: today,
              l10n: l10n,
              sleep: [
                for (final night in sleep) (night.bedtime, night.wakeTime),
              ],
              sleepHours: sleepHours,
              doseWindows: ref.watch(energyDoseWindowsProvider),
              doseDays: ref.watch(energyDoseDaysProvider),
              onOpenDay: (day) => _show(EnergyPeriod.day(day)),
              onOpenCheckIn: _openCheckIn,
            ),
          ),
          for (final module in view.order)
            if (view.isVisible(module))
              ..._module(
                module,
                l10n: l10n,
                report: report,
                filter: filter,
                sleepAsync: sleepAsync,
                sleepHours: sleepHours,
              ),
        ],
      );
    }

    return GlassScaffold(
      appBar: GlassAppBar(
        title: Text(l10n.energyFocusTitle),
        actions: [
          GlassIconButton(
            tooltip: l10n.energyFocusOrganize,
            icon: Icons.dashboard_customize_outlined,
            onPressed: () => showEnergyOrganizeSheet(context),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _reload(sleepWindow),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                AppSpacing.screenV,
                AppSpacing.screenH,
                12,
              ),
              sliver: SliverToBoxAdapter(
                child: _Header(
                  l10n: l10n,
                  period: period,
                  today: today,
                  filter: filter,
                  report: entries == null ? null : report,
                  onSelectKind: (kind) => _selectKind(kind, period),
                  onPrevious: () => _show(period.previous),
                  onNext: period.canGoNext(today)
                      ? () => _show(period.next(today))
                      : null,
                  onFilters: () => showEnergyFilterSheet(context),
                  onClear: _clearFilters,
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
              sliver: body,
            ),
          ],
        ),
      ),
    );
  }

  void _clearFilters() =>
      ref.read(energyFilterProvider.notifier).state = const EnergyFilter();

  /// O bloco que depende de uma série oculta, ou de mais de um dia, sai junto.
  List<Widget> _module(
    EnergyModule module, {
    required AppLocalizations l10n,
    required EnergyReport report,
    required EnergyFilter filter,
    required AsyncValue<Object?> sleepAsync,
    required Map<String, double> sleepHours,
  }) {
    final isDay = report.period.kind == EnergyPeriodKind.day;
    final energy = filter.shows(EnergySeries.energy);
    final focus = filter.shows(EnergySeries.focus);

    List<Widget> card(Widget child, {String? hint}) => [
      SliverPadding(
        padding: const EdgeInsets.only(top: 12),
        sliver: SliverToBoxAdapter(
          child: EnergyModuleCard(
            key: ValueKey(module),
            title: moduleLabel(l10n, module),
            hint: hint,
            child: child,
          ),
        ),
      ),
    ];

    switch (module) {
      case EnergyModule.summary:
        if (!energy && !focus) return const [];
        return card(EnergySummary(report: report, filter: filter, l10n: l10n));
      case EnergyModule.byHour:
        if (isDay || (!energy && !focus)) return const [];
        String hour(int value) => l10n.energyFocusHours('${value % 24}');
        return card(
          hint: l10n.energyFocusByHourHint,
          EnergyGroupRows(
            filter: filter,
            l10n: l10n,
            rows: [
              for (final MapEntry(:key, :value) in report.byHour.entries)
                (
                  l10n.energyFocusRange(
                    hour(key),
                    hour(key + EnergyReport.hourBlock),
                  ),
                  value,
                ),
            ],
          ),
        );
      case EnergyModule.byWeekday:
        if (isDay || (!energy && !focus)) return const [];
        final format = DateFormat.EEEE(l10n.localeName);
        return card(
          EnergyGroupRows(
            filter: filter,
            l10n: l10n,
            rows: [
              for (final MapEntry(:key, :value) in report.byWeekday.entries)
                // 1º de janeiro de 2024 foi uma segunda-feira.
                (capitalize(format.format(DateTime(2024, 1, key))), value),
            ],
          ),
        );
      case EnergyModule.focusStates:
        if (!focus) return const [];
        return card(EnergyFocusStates(report: report, l10n: l10n));
      case EnergyModule.sleep:
        if (!energy || !filter.shows(EnergySeries.sleep)) return const [];
        return card(
          hint: isDay ? null : l10n.energyFocusSleepHint,
          EnergySleepModule(
            days: report.sleepEnergyDays(sleepHours),
            period: report.period,
            loading: sleepAsync.isLoading && !sleepAsync.hasValue,
            failed: sleepAsync.hasError && !sleepAsync.hasValue,
            l10n: l10n,
            onOpenDay: (day) => _show(EnergyPeriod.day(day)),
          ),
        );
      case EnergyModule.checkIns:
        return _checkInList(l10n, report, filter, showDate: !isDay);
    }
  }

  List<Widget> _checkInList(
    AppLocalizations l10n,
    EnergyReport report,
    EnergyFilter filter, {
    required bool showDate,
  }) {
    final entries = report.all.entries;
    final shown = entries.length < _listed ? entries.length : _listed;
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(0, AppSpacing.section, 0, 8),
        sliver: SliverToBoxAdapter(
          child: Semantics(
            header: true,
            child: Text(
              moduleLabel(l10n, EnergyModule.checkIns),
              key: const ValueKey(EnergyModule.checkIns),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
      ),
      SliverList.separated(
        itemCount: shown,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          // O mais recente primeiro.
          final entry = entries[entries.length - 1 - index];
          return EnergyCheckInRow(
            key: ValueKey(entry.id),
            entry: entry,
            filter: filter,
            showDate: showDate,
            l10n: l10n,
            onTap: () => _openCheckIn(entry),
          );
        },
      ),
      if (shown < entries.length)
        SliverToBoxAdapter(
          child: TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, kMinTapTarget),
              foregroundColor: Theme.of(context).colorScheme.onSurface,
            ),
            onPressed: () => setState(() => _listed += 2 * _listPage),
            child: Text(l10n.energyFocusShowMore),
          ),
        ),
      const SliverToBoxAdapter(child: SizedBox(height: 12)),
    ];
  }
}

/// Período, setas, filtros e quantos check-ins entraram.
class _Header extends StatelessWidget {
  const _Header({
    required this.l10n,
    required this.period,
    required this.today,
    required this.filter,
    required this.report,
    required this.onSelectKind,
    required this.onPrevious,
    required this.onNext,
    required this.onFilters,
    required this.onClear,
  });

  final AppLocalizations l10n;
  final EnergyPeriod period;
  final DateTime today;
  final EnergyFilter filter;
  final EnergyReport? report;
  final ValueChanged<EnergyPeriodKind> onSelectKind;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onFilters;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    final active = filter.activeCount;
    final report = this.report;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final (kind, label) in [
              (EnergyPeriodKind.day, l10n.energyFocusPeriodDay),
              (EnergyPeriodKind.week, l10n.energyFocusPeriodWeek),
              (EnergyPeriodKind.month, l10n.energyFocusPeriodMonth),
              (EnergyPeriodKind.custom, l10n.energyFocusPeriodCustom),
            ])
              GlassChoiceChip(
                label: label,
                selected: period.kind == kind,
                onTap: () => onSelectKind(kind),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            IconButton(
              tooltip: l10n.energyFocusPrevious,
              constraints: const BoxConstraints(
                minWidth: kMinTapTarget,
                minHeight: kMinTapTarget,
              ),
              onPressed: onPrevious,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  formatPeriod(l10n, period, today),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ),
            IconButton(
              tooltip: l10n.energyFocusNext,
              constraints: const BoxConstraints(
                minWidth: kMinTapTarget,
                minHeight: kMinTapTarget,
              ),
              onPressed: onNext,
              icon: const Icon(AppIcons.chevron),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: ink),
              onPressed: onFilters,
              icon: const Icon(Icons.tune_rounded, size: 18),
              label: Text(
                active == 0
                    ? l10n.energyFocusFilters
                    : l10n.energyFocusFiltersActive(active),
              ),
            ),
            if (active > 0)
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(kMinTapTarget, kMinTapTarget),
                  foregroundColor: ink,
                ),
                onPressed: onClear,
                child: Text(l10n.energyFocusClear),
              ),
          ],
        ),
        if (report != null) ...[
          const SizedBox(height: 8),
          Text(
            report.all.count == report.totalInPeriod
                ? l10n.energyFocusCount(report.totalInPeriod)
                : l10n.energyFocusCountFiltered(
                    report.all.count,
                    report.totalInPeriod,
                  ),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.text, this.action, this.onAction});

  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassSurface(
      padding: const EdgeInsets.all(AppSpacing.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          if (action case final action?) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.onSurface,
              ),
              onPressed: onAction,
              child: Text(action),
            ),
          ],
        ],
      ),
    );
  }
}
