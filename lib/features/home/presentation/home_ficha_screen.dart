import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/l10n_labels.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/localization/pattern_labels.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/widgets/async_placeholders.dart';
import '../../../app/lumen_shell.dart';
import '../../calendar/presentation/day_digest_sheet.dart';
import '../../medications/domain/medication_log.dart';
import '../../medications/presentation/providers/medication_providers.dart';
import '../../profile/presentation/profile_photo.dart';
import '../../profile/data/user_profile_repository.dart';
import '../../routine_mood/domain/day_state.dart';
import '../../routine_mood/domain/mood_entry.dart';
import '../../routine_mood/presentation/daily_routine_screen.dart';
import '../../energy_curve/presentation/energy_curve_card.dart';
import '../../mental_battery/presentation/mental_battery_card.dart';
import '../../sleep_analytics/domain/pattern_finding.dart';
import '../../sleep_analytics/presentation/pattern_providers.dart';
import '../../sleep_analytics/presentation/patterns_finding_card.dart';
import '../../sleep_analytics/presentation/patterns_last_report.dart';
import '../../sleep_analytics/presentation/recovery_dashboard_card.dart';
import '../../sleep_analytics/presentation/sleep_dashboard_card.dart';
import '../../tasks/domain/task_period.dart';
import '../../tasks/presentation/task_providers.dart';
import '../../app_update/presentation/app_update_banner.dart';
import '../../app_update/presentation/app_update_providers.dart';
import '../../../core/widgets/glass_icon_button.dart';
import '../../../core/widgets/glass_nav_bar.dart';
import '../../../core/time/civil_day.dart';
import '../../../core/time/lumen_day_store.dart';

/// Início: painel de leitura. Mostra o dia, o sono e os últimos dias; cada
/// card leva ao lugar onde a coisa se faz (Dia, Remédios, Meus dias).
class HomeFichaScreen extends ConsumerWidget {
  const HomeFichaScreen({super.key});

  /// Sem nome salvo, a saudação fica só "Bom dia".
  String _greeting(AppLocalizations l10n, String? name) {
    final hour = DateTime.now().hour;
    if (name == null) {
      if (hour < 12) return l10n.greetingMorningPlain;
      if (hour < 18) return l10n.greetingAfternoonPlain;
      return l10n.greetingEveningPlain;
    }
    if (hour < 12) return l10n.greetingMorning(name);
    if (hour < 18) return l10n.greetingAfternoon(name);
    return l10n.greetingEvening(name);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = ref.watch(appLocalizationsProvider);
    final profile = ref.watch(userProfileProvider);
    final displayName = profile.trimmedName;

    return Scaffold(
      extendBody: true,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(sleepHistoryProvider);
            ref.invalidate(recoveryHistoryProvider);
            ref.invalidate(todaySnapshotsProvider);
            ref.invalidate(todayDayStateProvider);
            ref.invalidate(appUpdateOfferProvider);
            await ref.read(moodEntriesProvider.notifier).loadEntries();
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screenH,
              12,
              AppSpacing.screenH,
              GlassNavBar.reservedBottom(context),
            ),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _greeting(l10n, displayName),
                          style: theme.textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.homePanelSubtitle,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _ProfileAvatarButton(name: profile.trimmedName, l10n: l10n),
                ],
              ),
              const SizedBox(height: AppSpacing.section),
              const AppUpdateBanner(),
              _SectionTitle(text: l10n.homeTodayTitle),
              const SizedBox(height: 12),
              Semantics(
                hint: l10n.navOpensTabHint(l10n.navMeds),
                child: RepaintBoundary(
                  child: _MedWindowCard(
                    l10n: l10n,
                    onOpen: () => openMedicationsScreen(context),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Semantics(
                hint: l10n.navOpensTabHint(l10n.navRoutine),
                child: RepaintBoundary(
                  child: _AnchorCard(
                    l10n: l10n,
                    onOpen: () => openRoutineScreen(context),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const RepaintBoundary(child: SleepDashboardCard()),
              const SizedBox(height: 12),
              const RepaintBoundary(child: RecoveryDashboardCard()),
              const SizedBox(height: 12),
              const RepaintBoundary(child: MentalBatteryCard()),
              const SizedBox(height: 12),
              const RepaintBoundary(child: EnergyCurveCard()),
              const SizedBox(height: 12),
              RepaintBoundary(child: _InsightsCard(l10n: l10n)),
              const SizedBox(height: AppSpacing.section),
              Row(
                children: [
                  Expanded(child: _SectionTitle(text: l10n.homeMyDaysTitle)),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, kMinTapTarget),
                    ),
                    onPressed: () => openRoutineCalendarScreen(context),
                    child: Text(l10n.homeOpenCalendar),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              RepaintBoundary(child: _RecentEntries(l10n: l10n)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    // Na mesma margem dos cards.
    return Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    );
  }
}

/// Única porta do Início para Perfil e ajustes: a inicial da pessoa, ou o
/// ícone de pessoa quando não há nome salvo.
class _ProfileAvatarButton extends ConsumerWidget {
  const _ProfileAvatarButton({required this.name, required this.l10n});

  final String? name;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;
    final saved = name;
    final hasPhoto = ref.watch(profilePhotoFileProvider).valueOrNull != null;
    return GlassIconButton(
      tooltip: l10n.profileTitle,
      icon: AppIcons.person,
      onPressed: () => openProfileScreen(context),
      child: hasPhoto
          ? ExcludeSemantics(child: ProfilePhotoCircle(size: 40, name: saved))
          : saved == null
          ? null
          : ExcludeSemantics(
              child: Text(
                saved.characters.first.toUpperCase(),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
    );
  }
}

class _MedWindowCard extends ConsumerWidget {
  const _MedWindowCard({required this.l10n, required this.onOpen});

  final AppLocalizations l10n;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(todayMedicationLogsProvider).value ?? const [];
    ref.watch(medicationsListProvider); // invalida card quando a lista muda
    final theme = Theme.of(context);
    final taken = logs.where((l) => l.isTaken).length;
    final pending = logs.where((l) => l.isPending).toList();
    final MedicationLog? next = pending.isEmpty ? null : pending.first;
    return _SurfaceCard(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                AppIcons.medication,
                color: AppColors.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.medicationsCardTitle,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (logs.isNotEmpty)
                Text(
                  l10n.homeTakenTodayCount(taken, logs.length),
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
          if (logs.isNotEmpty) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.pill),
              child: LinearProgressIndicator(
                minHeight: 8,
                value: taken / logs.length,
                backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                valueColor: const AlwaysStoppedAnimation(AppColors.primary),
              ),
            ),
          ],
          if (next != null) ...[
            const SizedBox(height: 8),
            Text(
              '${next.medicationName} · ${DateFormat.Hm(l10n.localeName).format(next.scheduledTime)}',
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (logs.any((log) => log.awaitsConfirmation)) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.hourglass_top_rounded,
                  size: 14,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 4),
                Text(
                  l10n.homeMedsAwaitingConfirm(
                    logs.where((log) => log.awaitsConfirmation).length,
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
          if (logs.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l10n.homeNoMedsForToday,
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}

/// O padrão mais forte do período escolhido em Seus padrões. O card aparece
/// sempre: sem padrão, diz o que falta, e o toque abre a tela.
class _InsightsCard extends ConsumerWidget {
  const _InsightsCard({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final period = ref.watch(patternPeriodProvider);
    final async = ref.watch(lastPatternReportProvider(period));
    final report = async.valueOrNull;
    final strongest = report?.patterns.firstOrNull;
    return Semantics(
      button: true,
      hint: l10n.navOpensScreenHint(l10n.patternsScreenTitle),
      child: GlassSurface(
        tint: strongest == null ? null : AppColors.primary,
        padding: const EdgeInsets.all(AppSpacing.card),
        onTap: () => openPatternsScreen(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(AppIcons.brain, size: 20, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.homeBrainPatternsTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Icon(
                  AppIcons.chevron,
                  size: 20,
                  color: AppColors.mutedText(isDark),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (strongest != null)
              _StrongestPattern(finding: strongest, l10n: l10n)
            else if (report == null && async.isLoading)
              const SlotSkeleton(height: 44)
            else
              Text(
                report == null
                    ? l10n.patternsLoadError
                    : report.checkInDays < patternMinDays
                    ? l10n.homePatternsCollecting(report.checkInDays)
                    : report.findings.any(
                        (f) => f.status == PatternStatus.noDifference,
                      )
                    ? l10n.homePatternsNoneYet(report.periodDays)
                    : l10n.homePatternsNeedData,
                style: theme.textTheme.bodyMedium,
              ),
          ],
        ),
      ),
    );
  }
}

class _StrongestPattern extends StatelessWidget {
  const _StrongestPattern({required this.finding, required this.l10n});

  final PatternFinding finding;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          patternTitle(l10n, finding.rule),
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          patternSentence(l10n, finding),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PatternConfidenceBadge(finding: finding, l10n: l10n),
            Text(
              l10n.patternsBasedOn(finding.basedOnDays),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ],
    );
  }
}

class _RecentEntries extends ConsumerWidget {
  const _RecentEntries({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final moodAsync = ref.watch(moodEntriesProvider);
    return moodAsync.when(
      loading: () => const SlotSkeleton(height: 72, bars: 2),
      error: (err, _) => Text(l10n.errorLoading('$err')),
      data: (entries) {
        if (entries.isEmpty) {
          return GlassSurface(
            padding: const EdgeInsets.all(AppSpacing.card),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      AppIcons.checkin,
                      color: AppColors.mutedText(
                        theme.brightness == Brightness.dark,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.homeNoEntriesYet,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Semantics(
                    hint: l10n.navOpensTabHint(l10n.navRoutine),
                    child: TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, kMinTapTarget),
                      ),
                      onPressed: () => openRoutineScreen(context),
                      child: Text(l10n.homeGoToCheckIn),
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        final shown = entries.take(3).toList();
        final isDark = theme.brightness == Brightness.dark;
        return GlassSurface(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                for (var i = 0; i < shown.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 0.75,
                      indent: AppSpacing.card + 36 + 12,
                      endIndent: AppSpacing.card,
                      color: AppColors.glassBorder(isDark),
                    ),
                  _RecentEntryRow(
                    entry: shown[i],
                    l10n: l10n,
                    today: ref.watch(lumenTodayProvider),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Uma linha de Meus dias: humor, foco e energia, e quando foi.
class _RecentEntryRow extends StatelessWidget {
  const _RecentEntryRow({
    required this.entry,
    required this.l10n,
    required this.today,
  });

  final MoodEntry entry;
  final AppLocalizations l10n;

  /// Dia da pessoa de agora. "Hoje" e "Ontem" seguem o dia do check-in, que
  /// vira no sono: o das 01:20, antes de dormir, é de ontem.
  final DateTime today;

  String _when(MoodEntry entry) {
    final locale = l10n.localeName;
    final time = DateFormat.Hm(locale).format(entry.timestamp);
    final back = civilDaysBetween(entry.day, today);
    if (back == 0) return l10n.homeEntryToday(time);
    if (back == 1) return l10n.homeEntryYesterday(time);
    return l10n.homeEntryOnDate(
      DateFormat.MMMd(locale).format(entry.day),
      time,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;
    return InkWell(
      onTap: () => showDayDigestSheet(context, entry.timestamp),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.card,
            vertical: 10,
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.22 : 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  AppIcons.forValence(entry.valence),
                  color: accent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.valenceLabel(l10n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${entry.focus.label(l10n)} · ${entry.energy.label(l10n)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: muted,
                        fontSize: kMinBodySecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _when(entry),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: muted,
                  fontSize: kMinBodySecondary,
                ),
              ),
              const SizedBox(width: 2),
              Icon(AppIcons.chevron, size: 20, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnchorCard extends ConsumerWidget {
  const _AnchorCard({required this.l10n, required this.onOpen});

  final AppLocalizations l10n;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = ref.watch(lumenTodayProvider);
    final todayTasks = (ref.watch(tasksListProvider).value ?? const [])
        .where((task) => TaskPeriod.appliesOn(task, now))
        .toList();
    final done = todayTasks
        .where((task) => TaskPeriod.isCompletedInCurrentPeriod(task, now))
        .length;
    final focus = resolveDayFocus(
      ref.watch(todayDayStateProvider).mainFocusAnchor,
      todayTasks.map((task) => task.title),
    );
    return _SurfaceCard(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(AppIcons.anchor, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.homeDayAnchorTitle,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (todayTasks.isNotEmpty)
                Text(
                  l10n.homeTasksDoneToday(done, todayTasks.length),
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            focus.isEmpty ? l10n.homeDayAnchorEmpty : focus,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.brightness == Brightness.dark
                  ? AppColors.textLight
                  : AppColors.textDark,
              fontWeight: focus.isEmpty ? null : FontWeight.w600,
            ),
          ),
          if (todayTasks.isNotEmpty) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.pill),
              child: LinearProgressIndicator(
                minHeight: 8,
                value: done / todayTasks.length,
                backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                valueColor: const AlwaysStoppedAnimation(AppColors.primary),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      padding: const EdgeInsets.all(AppSpacing.card),
      onTap: onTap,
      child: SizedBox(width: double.infinity, child: child),
    );
  }
}
