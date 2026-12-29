import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/widgets/async_placeholders.dart';
import '../../../app/lumen_shell.dart';
import '../../tasks/domain/task_item.dart';
import '../../tasks/domain/task_period.dart';
import '../../tasks/presentation/task_providers.dart';
import '../../bedtime/presentation/wind_down_card.dart';
import '../../cycle/domain/cycle.dart';
import '../../calm/presentation/calm_day_line.dart';
import '../../cycle/presentation/cycle_day_tool.dart';
import '../../exit_checklist/presentation/exit_checklist_card.dart';
import '../../hyperfocus_expenses/presentation/expense_sheet.dart';
import '../../unstuck_assistant/domain/inertia.dart';
import '../../unstuck_assistant/domain/unstuck_session.dart';
import '../../unstuck_assistant/presentation/unstuck_providers.dart';
import '../../unstuck_assistant/presentation/unstuck_sheet.dart';
import '../domain/day_state.dart';
import '../domain/routine_snapshot.dart';
import 'check_in_sheet.dart';
import 'day_closing_line.dart';
import 'routine_notes_sheet.dart';
import 'routine_providers.dart';
import 'routine_snapshot_card.dart';

export 'routine_providers.dart';
import '../../../core/widgets/glass_nav_bar.dart';
import '../../../core/widgets/glass_toast.dart';
import '../../../core/time/civil_day.dart';
import '../../../core/time/lumen_day_store.dart';

/// Aba Dia: onde se faz. Cada bloco grava sozinho: carinha abre o Check-in,
/// tarefa e Foco gravam no toque, água grava no toque, notas têm gaveta.
class DailyRoutineScreen extends ConsumerWidget {
  const DailyRoutineScreen({super.key});

  Future<void> _openCheckIn(
    BuildContext context,
    AppLocalizations l10n,
    int valence,
  ) async {
    HapticFeedback.selectionClick();
    final saved = await CheckInSheet.show(context, valence: valence);
    if (saved == true && context.mounted) {
      showGlassToast(context, l10n.checkInSaved);
    }
  }

  Future<void> _openNotes(BuildContext context, AppLocalizations l10n) async {
    final saved = await RoutineNotesSheet.show(context);
    if (saved == true && context.mounted) {
      showGlassToast(context, l10n.routineNoteSaved);
    }
  }

  /// Des-Trava com o Foco do dia, se ele ainda for uma tarefa de hoje por
  /// fazer. Foco já concluído não é o que trava a pessoa.
  void _openUnstuck(BuildContext context, WidgetRef ref) {
    final today = ref.read(lumenTodayProvider);
    final tasks = ref.read(tasksListProvider).valueOrNull ?? const <TaskItem>[];
    final open = [
      for (final task in tasks)
        if (TaskPeriod.appliesOn(task, today) &&
            !TaskPeriod.isCompletedInCurrentPeriod(task, today))
          task,
    ];
    final focus = resolveDayFocus(
      ref.read(todayDayStateProvider).mainFocusAnchor,
      open.map((task) => task.title),
    );
    String? firstPart;
    for (final task in open) {
      if (focus.isEmpty || task.title.trim() != focus) continue;
      firstPart = task.microSteps.firstOrNull;
      break;
    }
    UnstuckSheet.show(
      context,
      taskTitle: focus.isEmpty ? null : focus,
      firstPart: firstPart,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = ref.watch(appLocalizationsProvider);
    final snapshots = ref.watch(todaySnapshotsProvider).value ?? const [];
    final dayState = ref.watch(todayDayStateProvider);
    final tasksAsync = ref.watch(tasksListProvider);
    final muted = isDark ? AppColors.textMutedDark : AppColors.textMuted;
    final now = DateTime.now();
    int? todaySteps;
    for (final snap
        in ref.watch(recoveryHistoryProvider).valueOrNull ?? const []) {
      if (snap.date.year == now.year &&
          snap.date.month == now.month &&
          snap.date.day == now.day) {
        todaySteps = snap.steps;
      }
    }
    final inertia = showInertiaNudge(steps: todaySteps, now: now);
    final unstuckWeek = unstuckUsesThisWeek(
      ref.watch(unstuckSessionsProvider),
      ref.watch(lumenTodayProvider),
    );
    final unstuckHint = inertia
        ? l10n.inertiaNudge(todaySteps ?? 0)
        : unstuckWeek > 0
        ? l10n.unstuckWeekCount(unstuckWeek)
        : l10n.diaUnstuckPrompt;
    // O Dia mostra o dia da pessoa: de madrugada, antes de dormir, ainda é
    // o dia anterior.
    final todayFormatted = DateFormat(
      l10n.dateFormatFullPattern,
      l10n.localeName,
    ).format(ref.watch(lumenTodayProvider));

    return Scaffold(
      extendBody: true,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            12,
            AppSpacing.screenH,
            GlassNavBar.reservedBottom(context),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                todayFormatted.substring(0, 1).toUpperCase() +
                    todayFormatted.substring(1),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: isDark ? AppColors.primaryLight : AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.routineCompassTitle,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.routineCompassSubtitle,
                style: TextStyle(fontSize: 13, height: 1.4, color: muted),
              ),
              const SizedBox(height: AppSpacing.section),
              Semantics(
                button: true,
                label: l10n.diaUnstuckOpen,
                hint: unstuckHint,
                excludeSemantics: true,
                child: GlassSurface(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.card,
                    vertical: 12,
                  ),
                  onTap: () => _openUnstuck(context, ref),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.unstuck.withValues(
                            alpha: isDark ? 0.22 : 0.14,
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          AppIcons.unstuck,
                          size: 20,
                          color: AppColors.unstuck,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.diaUnstuckOpen,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              unstuckHint,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: inertia ? AppColors.unstuck : muted,
                                fontWeight: inertia ? FontWeight.w600 : null,
                                fontSize: kMinBodySecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(AppIcons.chevron, size: 20, color: muted),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const CalmDayLine(),
              const SizedBox(height: AppSpacing.section),
              const WindDownCard(),
              _SectionCard(
                icon: AppIcons.checkin,
                title: l10n.checkinSectionTitle,
                subtitle: l10n.checkinModalSubtitle,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _MoodQuickRow(
                      l10n: l10n,
                      onPick: (valence) => _openCheckIn(context, l10n, valence),
                    ),
                    const DayClosingLine(),
                    const DayClosingRequestListener(),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.section),
              _SectionCard(
                icon: AppIcons.tasks,
                title: l10n.microHabitsTitle,
                subtitle: l10n.dayChecklistSubtitle,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    tasksAsync.when(
                      loading: () => const FormSkeleton(),
                      error: (err, stack) =>
                          Text(l10n.errorWithDetails('$err')),
                      data: (tasks) => _TodayChecklist(
                        l10n: l10n,
                        tasks: tasks,
                        anchor: dayState.mainFocusAnchor,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, kMinTapTarget),
                          // Ícone na mesma margem do texto do card.
                          padding: const EdgeInsets.only(right: 12),
                        ),
                        onPressed: () => openTasksHub(context),
                        icon: const Icon(AppIcons.tasks, size: 18),
                        label: Text(l10n.tasksHubOpenFromDay),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.section),
              _SectionCard(
                icon: AppIcons.water,
                title: l10n.waterTitle,
                subtitle: l10n.waterSubtitle,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _WaterCounter(
                      l10n: l10n,
                      glasses: dayState.waterGlasses,
                      onChange: (delta) {
                        HapticFeedback.selectionClick();
                        ref
                            .read(routineHealthMirrorProvider.notifier)
                            .mergeDayState(waterDelta: delta);
                      },
                    ),
                    _ExternalIntakeLine(l10n: l10n),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.section),
              _SectionCard(
                icon: Icons.backpack_outlined,
                title: l10n.exitChecklistTitle,
                subtitle: l10n.exitChecklistSubtitle,
                child: const ExitChecklistGrid(),
              ),
              if (ref.watch(cycleDayModeProvider) != CycleDayMode.hidden) ...[
                const SizedBox(height: AppSpacing.section),
                _SectionCard(
                  icon: Icons.water_drop_outlined,
                  title: l10n.cycleSectionTitle,
                  subtitle: l10n.cycleDaySubtitle,
                  child: const CycleDayTool(),
                ),
              ],
              const SizedBox(height: AppSpacing.section),
              _SectionCard(
                icon: Icons.shopping_bag_outlined,
                title: l10n.expenseSectionTitle,
                subtitle: l10n.expenseSectionSubtitle,
                child: const ExpenseSummary(),
              ),
              const SizedBox(height: AppSpacing.section),
              _SectionCard(
                icon: AppIcons.therapist,
                title: l10n.routineNotesTitle,
                subtitle: l10n.routineNotesSubtitle,
                child: _NotesPreview(
                  l10n: l10n,
                  snapshots: snapshots,
                  onWrite: () => _openNotes(context, l10n),
                ),
              ),
              const SizedBox(height: 28),
              Text(
                l10n.routineTimelineTitle,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.routineTimelineCardsSubtitle,
                style: TextStyle(fontSize: 13, height: 1.4, color: muted),
              ),
              const SizedBox(height: 12),
              if (snapshots.isEmpty)
                Text(
                  l10n.routineTimelineEmpty,
                  style: theme.textTheme.bodyMedium,
                )
              else
                for (final snapshot in snapshots)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: RoutineSnapshotCard(snapshot: snapshot),
                  ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return GlassSurface(
      padding: const EdgeInsets.all(AppSpacing.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: isDark ? AppColors.primaryLight : AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: theme.textTheme.bodySmall),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

/// As 5 carinhas do Check-in. Cada uma abre a gaveta com o humor marcado.
class _MoodQuickRow extends ConsumerWidget {
  const _MoodQuickRow({required this.l10n, required this.onPick});

  final AppLocalizations l10n;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final today = ref.watch(lumenTodayProvider);
    DateTime? lastToday;
    for (final entry in ref.watch(moodEntriesProvider).value ?? const []) {
      if (entry.isDayClosing || !isSameCivilDay(entry.day, today)) continue;
      final at = entry.timestamp;
      if (lastToday == null || at.isAfter(lastToday)) lastToday = at;
    }
    final labels = [
      l10n.valenceVeryBad,
      l10n.valenceHeavy,
      l10n.valenceNeutral,
      l10n.valenceGood,
      l10n.valenceExcellent,
    ];
    final radius = BorderRadius.circular(AppRadii.input);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  label: labels[i],
                  hint: l10n.checkInOpenHint,
                  excludeSemantics: true,
                  child: ensureMinTapTarget(
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: radius,
                      child: InkWell(
                        onTap: () => onPick(i + 1),
                        borderRadius: radius,
                        overlayColor: glassInkOverlay,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 8,
                            horizontal: 2,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                AppIcons.forValence(i + 1),
                                size: 28,
                                color: isDark
                                    ? AppColors.primaryLight
                                    : AppColors.primary,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                labels[i],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: kMinBodySecondary,
                                  fontWeight: FontWeight.w500,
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
          ],
        ),
        if (lastToday != null) ...[
          const SizedBox(height: 8),
          Text(
            l10n.checkInLastAt(
              DateFormat.Hm(l10n.localeName).format(lastToday),
            ),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ],
      ],
    );
  }
}

/// Checklist de hoje com o Foco do dia no topo. Marcar tarefa e fixar a
/// âncora gravam no toque.
class _TodayChecklist extends ConsumerWidget {
  const _TodayChecklist({
    required this.l10n,
    required this.tasks,
    required this.anchor,
  });

  final AppLocalizations l10n;
  final List<TaskItem> tasks;
  final String anchor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = isDark ? AppColors.textMutedDark : AppColors.textMuted;
    final now = ref.watch(lumenTodayProvider);
    final todayTasks = tasks
        .where((task) => TaskPeriod.appliesOn(task, now))
        .toList();
    if (todayTasks.isEmpty) {
      return Text(l10n.tasksHubEmptyToday, style: theme.textTheme.bodyMedium);
    }
    // Título repetido: a primeira tarefa com o título salvo é o Foco.
    final anchorIndex = anchor.isEmpty
        ? -1
        : todayTasks.indexWhere((task) => task.title.trim() == anchor);
    final focus = anchorIndex < 0 ? '' : todayTasks[anchorIndex].title.trim();
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          container: true,
          label: focus.isEmpty
              ? l10n.dayFocusEmptyHint
              : '${l10n.taskDayAnchorBadge}: $focus',
          excludeSemantics: true,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: accent.withValues(
                alpha: focus.isEmpty
                    ? (isDark ? 0.08 : 0.06)
                    : (isDark ? 0.16 : 0.10),
              ),
              borderRadius: BorderRadius.circular(AppRadii.input),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    focus.isEmpty ? Icons.anchor_outlined : AppIcons.anchor,
                    size: 18,
                    color: focus.isEmpty ? muted : accent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: focus.isEmpty
                      ? Text(
                          l10n.dayFocusEmptyHint,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                            fontSize: kMinBodySecondary,
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.taskDayAnchorBadge,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: accent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              focus,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                ),
                if (focus.isNotEmpty)
                  IconButton(
                    tooltip: l10n.taskFocusOpen,
                    constraints: const BoxConstraints(
                      minWidth: kMinTapTarget,
                      minHeight: kMinTapTarget,
                    ),
                    icon: Icon(AppIcons.focusTarget, size: 20, color: accent),
                    onPressed: () =>
                        openTaskFocus(context, todayTasks[anchorIndex].id),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        ListView.builder(
          shrinkWrap: true,
          // Sem isso o ListView soma o recuo da barra de abas do MediaQuery.
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: todayTasks.length,
          itemBuilder: (context, index) {
            final task = todayTasks[index];
            final isDone = TaskPeriod.isCompletedInCurrentPeriod(task, now);
            final isAnchor = index == anchorIndex;
            final reminder = task.timeOfDay == null
                ? null
                : l10n.taskReminderChip(task.timeOfDay!);
            Future<void> toggle() async {
              HapticFeedback.selectionClick();
              await ref.read(tasksListProvider.notifier).toggleComplete(task);
            }

            return Row(
              children: [
                Expanded(
                  child: Semantics(
                    checked: isDone,
                    label: task.title,
                    excludeSemantics: true,
                    onTap: toggle,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadii.input),
                      onTap: toggle,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: kMinTapTarget + 4,
                        ),
                        child: Row(
                          children: [
                            Checkbox(
                              value: isDone,
                              onChanged: (_) => toggle(),
                              activeColor: AppColors.primary,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      task.title,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            fontWeight: isAnchor
                                                ? FontWeight.w700
                                                : FontWeight.w400,
                                            color: isDone ? muted : null,
                                            decoration: isDone
                                                ? TextDecoration.lineThrough
                                                : null,
                                          ),
                                    ),
                                    if (reminder != null)
                                      Text(
                                        reminder,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: muted,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.taskDayAnchorTooltip,
                  constraints: const BoxConstraints(
                    minWidth: kMinTapTarget,
                    minHeight: kMinTapTarget,
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    ref
                        .read(routineHealthMirrorProvider.notifier)
                        .mergeDayState(
                          mainFocusAnchor: isAnchor ? '' : task.title,
                        );
                  },
                  icon: Icon(
                    isAnchor ? AppIcons.anchor : Icons.anchor_outlined,
                    size: 20,
                    color: isAnchor ? AppColors.primary : muted,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// O que outros apps gravaram hoje no app de saúde (água e atenção plena).
/// Fica separado do contador: o copo do Lumen não é somado duas vezes.
class _ExternalIntakeLine extends ConsumerWidget {
  const _ExternalIntakeLine({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final intake = ref.watch(externalDayIntakeProvider).valueOrNull;
    if (intake == null || intake.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final muted = AppColors.mutedText(theme.brightness == Brightness.dark);
    final parts = <String>[
      if (intake.waterLiters > 0)
        l10n.externalWaterLiters(
          NumberFormat.decimalPatternDigits(
            locale: l10n.localeName,
            decimalDigits: 1,
          ).format(intake.waterLiters),
        ),
      if (intake.mindfulMinutes > 0)
        l10n.externalMindfulMinutes(intake.mindfulMinutes),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Text(
        l10n.externalIntakeToday(parts.join(' · ')),
        style: theme.textTheme.bodySmall?.copyWith(color: muted),
      ),
    );
  }
}

class _WaterCounter extends StatelessWidget {
  const _WaterCounter({
    required this.l10n,
    required this.glasses,
    required this.onChange,
  });

  final AppLocalizations l10n;
  final int glasses;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${(glasses * 250).clamp(0, 2000)}',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                  Flexible(
                    child: Text(
                      l10n.waterGoalSuffix,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ExcludeSemantics(
                child: Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (var i = 0; i < 8; i++)
                      Icon(
                        i < glasses ? Icons.water_drop_rounded : AppIcons.water,
                        size: 20,
                        color: i < glasses
                            ? accent
                            : muted.withValues(alpha: 0.4),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        DecoratedBox(
          decoration: BoxDecoration(
            color: accent.withValues(alpha: isDark ? 0.14 : 0.08),
            borderRadius: BorderRadius.circular(kMinTapTarget),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: l10n.waterRemoveTooltip,
                constraints: const BoxConstraints(
                  minWidth: kMinTapTarget,
                  minHeight: kMinTapTarget,
                ),
                color: accent,
                icon: const Icon(Icons.remove_rounded),
                onPressed: glasses > 0 ? () => onChange(-1) : null,
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 20),
                child: Text(
                  '$glasses',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.waterAddTooltip,
                constraints: const BoxConstraints(
                  minWidth: kMinTapTarget,
                  minHeight: kMinTapTarget,
                ),
                color: accent,
                icon: const Icon(Icons.add_rounded),
                onPressed: () => onChange(1),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Última nota do dia e o botão que abre a gaveta de Fechamento e pauta.
class _NotesPreview extends StatelessWidget {
  const _NotesPreview({
    required this.l10n,
    required this.snapshots,
    required this.onWrite,
  });

  final AppLocalizations l10n;
  final List<RoutineSnapshot> snapshots;
  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    RoutineSnapshot? last;
    for (final snapshot in snapshots) {
      final hasNote =
          snapshot.eveningReflection.trim().isNotEmpty ||
          (snapshot.therapistNotes?.trim().isNotEmpty ?? false);
      if (hasNote) last = snapshot;
    }
    final reflection = last?.eveningReflection.trim() ?? '';
    final notes = last?.therapistNotes?.trim() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (last == null)
          Text(l10n.routineNotesEmpty, style: theme.textTheme.bodyMedium)
        else ...[
          if (reflection.isNotEmpty)
            Text(
              l10n.exportRoutineReflection(reflection),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium,
            ),
          if (notes.isNotEmpty) ...[
            if (reflection.isNotEmpty) const SizedBox(height: 4),
            Text(
              l10n.exportRoutineNotes(notes),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ],
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, kMinTapTarget),
              // Ícone na mesma margem do texto do card.
              padding: const EdgeInsets.only(right: 12),
            ),
            onPressed: onWrite,
            icon: const Icon(AppIcons.edit, size: 18),
            label: Text(l10n.routineNotesWrite),
          ),
        ),
      ],
    );
  }
}
