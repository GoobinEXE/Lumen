import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/widgets/async_placeholders.dart';
import '../domain/hyperfocus_expense.dart';
import 'expense_providers.dart';

/// Moeda do idioma ativo (pt → R$).
NumberFormat expenseCurrency(String localeName) =>
    NumberFormat.simpleCurrency(locale: localeName);

/// Gaveta do gasto de hiperfoco: valor (obrigatório) e o que foi (opcional).
class ExpenseSheet extends ConsumerStatefulWidget {
  const ExpenseSheet({super.key});

  /// Devolve `true` quando o gasto foi salvo.
  static Future<bool?> show(BuildContext context) {
    return showLumenSheet<bool>(
      context: context,
      builder: (context) => const ExpenseSheet(),
    );
  }

  @override
  ConsumerState<ExpenseSheet> createState() => _ExpenseSheetState();
}

class _ExpenseSheetState extends ConsumerState<ExpenseSheet> {
  final _amount = TextEditingController();
  final _title = TextEditingController();
  final _amountFocus = FocusNode();
  final _titleFocus = FocusNode();
  bool _saving = false;

  double? get _value => parseExpenseAmount(_amount.text);

  @override
  void initState() {
    super.initState();
    for (final node in [_amountFocus, _titleFocus]) {
      node.addListener(() {
        if (!node.hasFocus) return;
        final fieldContext = node.context;
        if (fieldContext != null) lumenEnsureSheetFieldVisible(fieldContext);
      });
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    _amountFocus.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = _value;
    if (_saving || value == null) return;
    setState(() => _saving = true);
    HapticFeedback.lightImpact();
    await ref
        .read(expenseRepositoryProvider)
        .add(
          amount: value,
          at: DateTime.now(),
          day: ref.read(lumenTodayProvider),
          title: _title.text,
        );
    ref.invalidate(expensesProvider);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  InputDecoration _decoration(String hint, bool isDark) => InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.04),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadii.input),
      borderSide: BorderSide.none,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = ref.watch(appLocalizationsProvider);
    final symbol = expenseCurrency(l10n.localeName).currencySymbol;

    return GlassSheet(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        AppSpacing.sheetTop,
        AppSpacing.screenH,
        0,
      ),
      footer: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: _saving || _value == null ? null : _save,
          child: BusyButtonChild(busy: _saving, label: Text(l10n.expenseSave)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.expenseSheetTitle,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(l10n.expenseSheetSubtitle, style: theme.textTheme.bodySmall),
          const SizedBox(height: 16),
          Text(l10n.expenseAmountLabel, style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          TextField(
            controller: _amount,
            focusNode: _amountFocus,
            autofocus: true,
            scrollPadding: lumenSheetFieldScrollPadding,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            onChanged: (_) => setState(() {}),
            decoration: _decoration(
              '0,00',
              isDark,
            ).copyWith(prefixText: '$symbol '),
          ),
          const SizedBox(height: 16),
          Text(l10n.expenseTitleLabel, style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          TextField(
            controller: _title,
            focusNode: _titleFocus,
            scrollPadding: lumenSheetFieldScrollPadding,
            textCapitalization: TextCapitalization.sentences,
            decoration: _decoration(l10n.expenseTitleHint, isDark),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.expensePrivacyNote,
            style: TextStyle(
              fontSize: kMinBodySecondary,
              color: AppColors.mutedText(isDark),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bloco do Dia: total do mês, últimos gastos e o botão de registrar.
class ExpenseSummary extends ConsumerWidget {
  const ExpenseSummary({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = ref.watch(appLocalizationsProvider);
    final money = expenseCurrency(l10n.localeName);
    final expensesAsync = ref.watch(expensesProvider);
    final muted = AppColors.mutedText(isDark);

    return expensesAsync.when(
      loading: () => const FormSkeleton(),
      error: (err, _) => Text(l10n.errorWithDetails('$err')),
      data: (all) {
        final total = expensesTotalForMonth(all, ref.watch(lumenTodayProvider));
        final recent = [...all]
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              all.isEmpty
                  ? l10n.expenseEmpty
                  : l10n.expenseMonthTotal(money.format(total)),
              style: theme.textTheme.bodyMedium,
            ),
            for (final e in recent.take(3))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        e.title.isEmpty ? l10n.expenseUntitled : e.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    Text(
                      '${DateFormat.MMMd(l10n.localeName).format(e.createdAt)}'
                      ' · ${money.format(e.estimatedCost)}',
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                    IconButton(
                      tooltip: l10n.expenseDelete,
                      constraints: const BoxConstraints(
                        minWidth: kMinTapTarget,
                        minHeight: kMinTapTarget,
                      ),
                      icon: Icon(Icons.close_rounded, size: 18, color: muted),
                      onPressed: () async {
                        await ref.read(expenseRepositoryProvider).remove(e.id);
                        ref.invalidate(expensesProvider);
                      },
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, kMinTapTarget),
                  padding: const EdgeInsets.only(right: 12),
                ),
                onPressed: () => ExpenseSheet.show(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(l10n.expenseAdd),
              ),
            ),
          ],
        );
      },
    );
  }
}
