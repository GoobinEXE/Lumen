import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/localization/pattern_labels.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/widgets/async_placeholders.dart';
import '../../../core/widgets/glass_app_bar.dart';
import '../../../core/widgets/glass_choice_chip.dart';
import '../../../core/widgets/glass_nav_bar.dart';
import '../../health_sync/data/health_sync_prefs.dart';
import '../data/pattern_period_prefs.dart';
import '../domain/pattern_finding.dart';
import 'pattern_providers.dart';
import 'patterns_finding_card.dart';
import 'patterns_last_report.dart';
import 'sleep_dashboard_card.dart';

/// Seus padrões: as comparações entre dias com e sem um fator, na pilha do
/// Início (docs/FASE_3.md, etapa 3.2).
class PatternsScreen extends ConsumerStatefulWidget {
  const PatternsScreen({super.key});

  @override
  ConsumerState<PatternsScreen> createState() => _PatternsScreenState();
}

class _PatternsScreenState extends ConsumerState<PatternsScreen> {
  /// Cards que já fizeram a entrada das barras. Rolar para fora e voltar, ou
  /// trocar de período, não repete a animação.
  final _grown = <PatternRule>{};

  Future<void> _reload() async {
    final days = ref.read(patternPeriodProvider);
    ref.invalidate(patternHealthProvider);
    ref.invalidate(sleepHistoryProvider);
    ref.invalidate(recoveryHistoryProvider);
    try {
      await ref.read(patternHealthProvider(days).future);
    } catch (_) {
      // A tela já mostra o erro com o botão de tentar de novo.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ref.watch(appLocalizationsProvider);
    final period = ref.watch(patternPeriodProvider);
    final async = ref.watch(lastPatternReportProvider(period));
    final report = async.valueOrNull;

    return GlassScaffold(
      appBar: GlassAppBar(title: Text(l10n.patternsScreenTitle)),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                AppSpacing.screenV,
                AppSpacing.screenH,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: _Header(
                  l10n: l10n,
                  period: period,
                  checkInDays: report?.checkInDays,
                  loading: async.isLoading,
                  onSelect: (days) =>
                      ref.read(patternPeriodProvider.notifier).select(days),
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                AppSpacing.section,
                AppSpacing.screenH,
                GlassNavBar.reservedBottom(context),
              ),
              sliver: SliverMainAxisGroup(
                slivers: report != null
                    ? _results(l10n, report)
                    : [
                        SliverToBoxAdapter(
                          child: async.isLoading
                              ? const _LoadingCards()
                              : _LoadErrorCard(l10n: l10n, onRetry: _reload),
                        ),
                      ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _results(AppLocalizations l10n, PatternReport report) {
    final patterns = report.patterns;
    final watching = report.watching;
    return [
      if (patterns.isEmpty)
        SliverToBoxAdapter(
          child: _EmptyCard(l10n: l10n, periodDays: report.periodDays),
        )
      else ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _SectionTitle(text: l10n.patternsFoundTitle),
          ),
        ),
        SliverList.separated(
          itemCount: patterns.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (_, i) => PatternFindingCard(
            key: ValueKey(patterns[i].rule),
            finding: patterns[i],
            l10n: l10n,
            growBars: _grown.add(patterns[i].rule),
          ),
        ),
      ],
      if (watching.isNotEmpty)
        SliverPadding(
          padding: const EdgeInsets.only(top: AppSpacing.section),
          sliver: SliverToBoxAdapter(
            child: _WatchingSection(l10n: l10n, findings: watching),
          ),
        ),
    ];
  }
}

/// Fica no lugar enquanto o período carrega: só os cards trocam.
class _Header extends StatelessWidget {
  const _Header({
    required this.l10n,
    required this.period,
    required this.checkInDays,
    required this.loading,
    required this.onSelect,
  });

  final AppLocalizations l10n;
  final int period;

  /// `null` enquanto o relatório do período não chegou.
  final int? checkInDays;
  final bool loading;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final days = checkInDays;
    final countStyle = theme.textTheme.bodySmall;
    final countHeight =
        MediaQuery.textScalerOf(context).scale(countStyle?.fontSize ?? 13) *
        (countStyle?.height ?? 1.4);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.patternsIntro, style: theme.textTheme.bodyMedium),
        TextButton.icon(
          style: TextButton.styleFrom(
            minimumSize: const Size(0, kMinTapTarget),
            padding: EdgeInsets.zero,
            alignment: AlignmentDirectional.centerStart,
            foregroundColor: theme.colorScheme.onSurface,
            iconColor: patternAccent(isDark),
          ),
          onPressed: () => showPatternsHowSheet(context),
          icon: const Icon(AppIcons.info, size: 20, applyTextScaling: true),
          label: Text(l10n.patternsHowButton),
        ),
        const SizedBox(height: 12),
        _SectionTitle(text: l10n.patternsPeriodLabel),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final choice in patternPeriodChoices)
              GlassChoiceChip(
                label: l10n.patternsPeriodDays(choice),
                selected: choice == period,
                onTap: () => onSelect(choice),
              ),
          ],
        ),
        const SizedBox(height: 4),
        if (days != null)
          Text(l10n.patternsCheckInDays(days), style: countStyle)
        else
          SizedBox(
            height: countHeight,
            child: loading
                ? const Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: PulseSkeletonBar(width: 200),
                  )
                : null,
          ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Comparações que ainda não viraram padrão: só o nome e quantos dias já
/// foram comparados.
class _WatchingSection extends StatelessWidget {
  const _WatchingSection({required this.l10n, required this.findings});

  final AppLocalizations l10n;
  final List<PatternFinding> findings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(text: l10n.patternsWatchingTitle),
        const SizedBox(height: 2),
        Text(l10n.patternsWatchingSubtitle, style: theme.textTheme.bodySmall),
        const SizedBox(height: 12),
        GlassSurface(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.card,
            vertical: 4,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, finding) in findings.indexed) ...[
                if (i > 0) const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: MergeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          patternTitle(l10n, finding.rule),
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          patternStatusLabel(l10n, finding),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _EmptyCard extends ConsumerWidget {
  const _EmptyCard({required this.l10n, required this.periodDays});

  final AppLocalizations l10n;
  final int periodDays;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final canGoLonger = periodDays < patternPeriodChoices.last;
    return GlassSurface(
      padding: const EdgeInsets.all(AppSpacing.card),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(AppIcons.brain, color: AppColors.mutedText(isDark)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SectionTitle(text: l10n.patternsEmptyTitle),
                const SizedBox(height: 4),
                Text(
                  [
                    l10n.patternsEmptyBody,
                    if (canGoLonger) l10n.patternsEmptyLonger,
                  ].join(' '),
                  style: theme.textTheme.bodyMedium,
                ),
                if (!ref.watch(healthSyncEnabledProvider)) ...[
                  const SizedBox(height: 12),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.colorScheme.onSurface,
                    ),
                    onPressed: () => connectHealthFromCard(context, ref),
                    child: Text(l10n.healthSyncConfirmButton),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadErrorCard extends StatelessWidget {
  const _LoadErrorCard({required this.l10n, required this.onRetry});

  final AppLocalizations l10n;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassSurface(
      padding: const EdgeInsets.all(AppSpacing.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.patternsLoadError,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: theme.colorScheme.onSurface,
            ),
            onPressed: onRetry,
            child: Text(l10n.patternsRetry),
          ),
        ],
      ),
    );
  }
}

class _LoadingCards extends StatelessWidget {
  const _LoadingCards();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [_LoadingCard(), SizedBox(height: 12), _LoadingCard()],
    );
  }
}

/// Mesma ordem do card pronto: título, frase e as duas barras.
class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    return const GlassSurface(
      padding: EdgeInsets.all(AppSpacing.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PulseSkeletonBar(width: 200, height: 18),
          SizedBox(height: 16),
          SlotSkeleton(height: 56, bars: 3),
          SizedBox(height: 24),
          PulseSkeletonBar(height: 10, borderRadius: 4),
          SizedBox(height: 28),
          PulseSkeletonBar(height: 10, borderRadius: 4),
        ],
      ),
    );
  }
}

/// O método da comparação em cinco parágrafos.
Future<void> showPatternsHowSheet(BuildContext context) {
  return showLumenSheet<void>(
    context: context,
    builder: (context) => const GlassSheet(child: PatternsHowContent()),
  );
}

class PatternsHowContent extends StatelessWidget {
  const PatternsHowContent({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.patternsHowButton,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        for (final paragraph in [
          l10n.patternsHowDays,
          l10n.patternsHowThreshold,
          l10n.patternsHowConfidence,
          l10n.patternsHowToday,
          l10n.patternsHowCause,
        ]) ...[
          const SizedBox(height: 14),
          Text(
            paragraph,
            style: theme.textTheme.bodyMedium?.copyWith(color: ink),
          ),
        ],
      ],
    );
  }
}
