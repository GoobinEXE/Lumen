import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/responsive.dart';
import '../domain/hyperfocus_expense.dart';
import 'expense_format.dart';

/// Um gasto numa lista: o que foi, quando e quanto. O toque edita.
class ExpenseRow extends ConsumerWidget {
  const ExpenseRow({
    super.key,
    required this.expense,
    required this.onTap,
    this.showDay = false,
  });

  final HyperfocusExpense expense;
  final VoidCallback onTap;

  /// Mostra o dia da compra. Sem isso, mostra só a hora, quando há.
  final bool showDay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = AppColors.mutedText(theme.brightness == Brightness.dark);
    final l10n = ref.watch(appLocalizationsProvider);
    final locale = l10n.localeName;
    final at = expense.occurredAt;
    final when = showDay
        ? DateFormat.MMMd(locale).format(expense.day)
        : at == null
        ? null
        : DateFormat.Hm(locale).format(at);
    final amount = Text(
      expenseCurrency(locale).format(expense.estimatedCost),
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurface,
        fontWeight: FontWeight.w600,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final what = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          expense.title.isEmpty ? l10n.expenseUntitled : expense.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface,
          ),
        ),
        if (when != null)
          Text(when, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
      ],
    );
    // Texto grande: o valor desce para a linha de baixo.
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.3;

    return MergeSemantics(
      child: Semantics(
        button: true,
        onTapHint: l10n.expenseRowHint,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.input),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kMinTapTarget),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: stacked
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [what, amount],
                    )
                  : Row(
                      children: [
                        Expanded(child: what),
                        const SizedBox(width: 12),
                        amount,
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
