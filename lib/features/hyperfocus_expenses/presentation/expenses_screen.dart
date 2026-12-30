import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../../core/widgets/async_placeholders.dart';
import '../../../core/widgets/glass_app_bar.dart';
import '../../../core/widgets/glass_nav_bar.dart';
import '../../../core/widgets/lumen_fab.dart';
import '../domain/expense_month.dart';
import '../domain/hyperfocus_expense.dart';
import 'expense_format.dart';
import 'expense_month_chart.dart';
import 'expense_providers.dart';
import 'expense_row.dart';
import 'expense_sheet.dart';

/// Gastos impulsivos mês a mês, na pilha do Dia: total, mês anterior, barras
/// e a lista por dia da compra.
class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key});

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  /// Mês escolhido nas setas; nulo é o mês atual.
  DateTime? _month;

  Future<void> _open([HyperfocusExpense? expense]) async {
    final day = await ExpenseSheet.show(context, expense: expense);
    if (day == null || !mounted) return;
    // Compra salva em outro mês: a tela vai até ela.
    setState(() => _month = DateTime(day.year, day.month));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ref.watch(appLocalizationsProvider);
    final today = ref.watch(lumenTodayProvider);
    final async = ref.watch(expensesProvider);
    final all = async.valueOrNull;
    final hasAny =
        all?.any((e) => e.status == ExpenseStatus.purchased) ?? false;

    return GlassScaffold(
      appBar: GlassAppBar(title: Text(l10n.expenseScreenTitle)),
      // Sem nenhum gasto, o botão fica no próprio estado vazio.
      floatingActionButton: hasAny
          ? Semantics(
              button: true,
              label: l10n.expenseAdd,
              child: LumenFab(
                onPressed: _open,
                icon: AppIcons.add,
                tooltip: l10n.expenseAdd,
              ),
            )
          : null,
      body: all == null
          ? ListView(
              padding: const EdgeInsets.all(AppSpacing.screenH),
              children: [
                async.isLoading
                    ? const FormSkeleton()
                    : _LoadError(
                        l10n: l10n,
                        onRetry: () => ref.invalidate(expensesProvider),
                      ),
              ],
            )
          : _content(context, l10n, all, today, hasAny),
    );
  }

  Widget _content(
    BuildContext context,
    AppLocalizations l10n,
    List<HyperfocusExpense> all,
    DateTime today,
    bool hasAny,
  ) {
    final bottom = GlassNavBar.reservedBottom(context) + 72;
    if (!hasAny) {
      return ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenH,
          AppSpacing.screenV,
          AppSpacing.screenH,
          bottom,
        ),
        children: [_Empty(l10n: l10n, onAdd: _open)],
      );
    }
    final range = expenseMonthRange(all, today);
    var month = _month ?? DateTime(today.year, today.month);
    if (month.isBefore(range.first)) month = range.first;
    if (month.isAfter(range.last)) month = range.last;
    final view = buildExpenseMonth(all, month, today: today);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            8,
            AppSpacing.screenH,
            0,
          ),
          sliver: SliverList.list(
            children: [
              _MonthSwitcher(
                l10n: l10n,
                month: month,
                onPrevious: month.isAfter(range.first)
                    ? () => setState(
                        () => _month = DateTime(month.year, month.month - 1),
                      )
                    : null,
                onNext: month.isBefore(range.last)
                    ? () => setState(
                        () => _month = DateTime(month.year, month.month + 1),
                      )
                    : null,
              ),
              const SizedBox(height: 8),
              _MonthCard(l10n: l10n, view: view, today: today),
              const SizedBox(height: AppSpacing.section),
            ],
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            0,
            AppSpacing.screenH,
            bottom,
          ),
          sliver: SliverList.separated(
            itemCount: view.days.length,
            separatorBuilder: (_, _) => const SizedBox(height: 16),
            itemBuilder: (_, i) =>
                _DayGroup(l10n: l10n, group: view.days[i], onOpen: _open),
          ),
        ),
      ],
    );
  }
}

class _MonthSwitcher extends StatelessWidget {
  const _MonthSwitcher({
    required this.l10n,
    required this.month,
    required this.onPrevious,
    required this.onNext,
  });

  final AppLocalizations l10n;
  final DateTime month;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final name = DateFormat.yMMMM(l10n.localeName).format(month);
    return Row(
      children: [
        IconButton(
          tooltip: l10n.expensePreviousMonth,
          constraints: const BoxConstraints(
            minWidth: kMinTapTarget,
            minHeight: kMinTapTarget,
          ),
          onPressed: onPrevious,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: Semantics(
            header: true,
            liveRegion: true,
            child: Text(
              toBeginningOfSentenceCase(name, l10n.localeName),
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        IconButton(
          tooltip: l10n.expenseNextMonth,
          constraints: const BoxConstraints(
            minWidth: kMinTapTarget,
            minHeight: kMinTapTarget,
          ),
          onPressed: onNext,
          icon: const Icon(AppIcons.chevron),
        ),
      ],
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({
    required this.l10n,
    required this.view,
    required this.today,
  });

  final AppLocalizations l10n;
  final ExpenseMonthView view;
  final DateTime today;

  /// Só os números dos dois meses. Mês em andamento compara com o anterior
  /// até o mesmo dia.
  String _comparison() {
    final locale = l10n.localeName;
    final money = expenseCurrency(locale);
    final previous = expenseMonthName(view.previousMonth, today, locale);
    if (view.previousTotal <= 0) return l10n.expenseCompareNone(previous);
    final total = money.format(view.previousTotal);
    final through = view.previousThroughDay;
    if (through != null) {
      final day = DateTime(
        view.previousMonth.year,
        view.previousMonth.month,
        through,
      );
      return l10n.expenseCompareToDate(
        DateFormat.MMMMd(locale).format(day),
        money.format(view.previousToDate),
        total,
      );
    }
    final diff = view.total - view.previousTotal;
    final shown = money.format(diff.abs());
    if (shown == money.format(0)) return l10n.expenseCompareSame(previous);
    return diff > 0
        ? l10n.expenseCompareMore(shown, previous, total)
        : l10n.expenseCompareLess(shown, previous, total);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locale = l10n.localeName;
    return GlassSurface(
      padding: const EdgeInsets.all(AppSpacing.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.expenseTotalLabel, style: theme.textTheme.bodySmall),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    expenseCurrency(locale).format(view.total),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(_comparison(), style: theme.textTheme.bodySmall),
          const SizedBox(height: 16),
          if (view.isEmpty)
            Text(
              l10n.expenseCompareNone(
                expenseMonthName(view.month, today, locale),
              ),
              style: theme.textTheme.bodyMedium,
            )
          else ...[
            Text(l10n.expenseChartTitle, style: theme.textTheme.titleSmall),
            const SizedBox(height: 12),
            ExpenseMonthChart(view: view, l10n: l10n),
          ],
        ],
      ),
    );
  }
}

class _DayGroup extends StatelessWidget {
  const _DayGroup({
    required this.l10n,
    required this.group,
    required this.onOpen,
  });

  final AppLocalizations l10n;
  final ExpenseDayGroup group;
  final ValueChanged<HyperfocusExpense> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = DateFormat.MMMMEEEEd(l10n.localeName).format(group.day);
    final several = group.expenses.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            children: [
              Text(
                toBeginningOfSentenceCase(date, l10n.localeName),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (several)
                Text(
                  expenseCurrency(l10n.localeName).format(group.total),
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        GlassSurface(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.card,
            vertical: 4,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, e) in group.expenses.indexed) ...[
                if (i > 0) const Divider(height: 1),
                ExpenseRow(expense: e, onTap: () => onOpen(e)),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.l10n, required this.onAdd});

  final AppLocalizations l10n;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassSurface(
      padding: const EdgeInsets.all(AppSpacing.card),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            Icons.shopping_bag_outlined,
            color: AppColors.mutedText(theme.brightness == Brightness.dark),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.expenseEmpty,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.expenseEmptyBody,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          ElevatedButton(onPressed: onAdd, child: Text(l10n.expenseAdd)),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.l10n, required this.onRetry});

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
          Text(l10n.expenseLoadError, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: theme.colorScheme.onSurface,
            ),
            onPressed: onRetry,
            child: Text(l10n.expenseRetry),
          ),
        ],
      ),
    );
  }
}
