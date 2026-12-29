import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/time/civil_day.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../../core/widgets/async_placeholders.dart';
import '../../../core/widgets/glass_choice_chip.dart';
import '../../../core/widgets/glass_toast.dart';
import '../../medications/presentation/widgets/system_time_picker.dart';
import '../domain/expense_moment.dart';
import '../domain/expense_month.dart';
import '../domain/hyperfocus_expense.dart';
import 'expense_format.dart';
import 'expense_providers.dart';
import 'expense_row.dart';
import 'expenses_screen.dart';

/// Gaveta do gasto impulsivo: valor (obrigatório), dia e hora da compra e o
/// que foi. Com [expense], edita ou apaga um registro.
class ExpenseSheet extends ConsumerStatefulWidget {
  const ExpenseSheet({super.key, this.expense});

  final HyperfocusExpense? expense;

  /// Devolve o dia da compra salva; nulo ao cancelar ou apagar.
  static Future<DateTime?> show(
    BuildContext context, {
    HyperfocusExpense? expense,
  }) {
    return showLumenSheet<DateTime>(
      context: context,
      builder: (context) => ExpenseSheet(expense: expense),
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
  late final String _locale;
  late final DateTime _today;
  late final String _initialAmount;
  late DateTime _day;
  DateTime? _at;

  /// Dia ou hora mudaram nesta gaveta. Sem mudança, o registro editado guarda
  /// exatamente o que tinha.
  bool _whenChanged = false;
  bool _futureTime = false;
  bool _saving = false;
  bool _saveFailed = false;

  HyperfocusExpense? get _editing => widget.expense;

  /// Valor atual. Texto intocado devolve o valor salvo, sem arredondar.
  double? get _value {
    final editing = _editing;
    if (editing != null && _amount.text == _initialAmount) {
      return editing.estimatedCost;
    }
    return parseExpenseAmount(
      _amount.text,
      decimalDigits: expenseDecimalDigits(_locale),
    );
  }

  bool get _tooLarge => (_value ?? 0) > maxExpenseAmount && !_untouchedAmount;
  bool get _untouchedAmount =>
      _editing != null && _amount.text == _initialAmount;

  @override
  void initState() {
    super.initState();
    _locale = ref.read(appLocalizationsProvider).localeName;
    _today = ref.read(lumenDayClockProvider).dayOf(DateTime.now());
    final editing = _editing;
    _initialAmount = editing == null
        ? ''
        : expenseAmountInput(editing.estimatedCost, _locale);
    _amount.text = _initialAmount;
    _title.text = editing?.title ?? '';
    _day = editing?.day ?? _today;
    _at = editing?.occurredAt;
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

  DateTime get _yesterday =>
      DateTime(_today.year, _today.month, _today.day - 1);

  /// Troca o dia e mantém a hora só quando ela foi informada para a compra e
  /// existe no novo dia. Num registro antigo a hora é a da anotação.
  void _setDay(DateTime day) {
    final target = civilDay(day);
    if (target == _day) return;
    final at = _at;
    final knownTime = _whenChanged || _editing?.purchasedAt != null;
    ExpenseMoment? moved;
    if (at != null && knownTime) {
      moved = resolveExpenseMoment(
        clock: ref.read(lumenDayClockProvider),
        day: target,
        minutesOfDay: at.hour * 60 + at.minute,
        now: DateTime.now(),
      );
    }
    setState(() {
      _day = target;
      _at = moved?.day == target ? moved?.at : null;
      _whenChanged = true;
      _futureTime = false;
    });
  }

  Future<void> _pickDay() async {
    FocusScope.of(context).unfocus();
    final oldest = DateTime(_today.year - 10);
    final picked = await showDatePicker(
      context: context,
      initialDate: _day.isAfter(_today) ? _today : _day,
      firstDate: _day.isBefore(oldest) ? _day : oldest,
      lastDate: _today,
    );
    if (picked != null && mounted) _setDay(picked);
  }

  Future<void> _pickTime() async {
    FocusScope.of(context).unfocus();
    final picked = await showSystemTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_at ?? DateTime.now()),
    );
    if (picked == null || !mounted) return;
    final moment = resolveExpenseMoment(
      clock: ref.read(lumenDayClockProvider),
      day: _day,
      minutesOfDay: picked.hour * 60 + picked.minute,
      now: DateTime.now(),
    );
    setState(() {
      _futureTime = moment == null;
      if (moment == null) return;
      _day = moment.day;
      _at = moment.at;
      _whenChanged = true;
    });
  }

  void _clearTime() {
    if (_at == null && !_futureTime) return;
    setState(() {
      _at = null;
      _futureTime = false;
      _whenChanged = true;
    });
  }

  Future<void> _save() async {
    final value = _value;
    if (_saving || value == null || _tooLarge) return;
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    HapticFeedback.lightImpact();
    final repository = ref.read(expenseRepositoryProvider);
    final editing = _editing;
    final bool saved;
    if (editing == null) {
      final now = DateTime.now();
      final all = await repository.add(
        amount: value,
        at: now,
        day: _day,
        purchasedAt: _at,
        timeUnknown: _at == null,
        title: _title.text,
      );
      saved = all.any((e) => e.createdAt == now);
    } else {
      var next = editing.withDetails(amount: value, title: _title.text.trim());
      if (_whenChanged) next = next.withPurchase(day: _day, at: _at);
      saved = (await repository.replace(next)).contains(next);
    }
    ref.invalidate(expensesProvider);
    if (!mounted) return;
    if (!saved) return _showSaveError();
    if (_day != _today) {
      showGlassToast(
        context,
        ref
            .read(appLocalizationsProvider)
            .expenseSavedOn(DateFormat.MMMMd(_locale).format(_day)),
      );
    }
    Navigator.of(context).pop(_day);
  }

  void _showSaveError() => setState(() {
    _saving = false;
    _saveFailed = true;
  });

  Future<void> _delete() async {
    final editing = _editing;
    if (editing == null || _saving) return;
    final l10n = ref.read(appLocalizationsProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.expenseDeleteConfirmTitle),
        content: Text(l10n.expenseDeleteConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancelButton),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.expenseDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    HapticFeedback.lightImpact();
    final left = await ref.read(expenseRepositoryProvider).remove(editing.id);
    ref.invalidate(expensesProvider);
    if (!mounted) return;
    if (left.any((e) => e.id == editing.id)) return _showSaveError();
    Navigator.of(context).pop();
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
    final money = expenseCurrency(_locale);
    final digits = expenseDecimalDigits(_locale);
    final symbolFirst = money.format(1).startsWith(money.currencySymbol);
    final value = _value;
    final at = _at;
    final otherDay = _day != _today && _day != _yesterday;
    final nightAfter = at != null && !isSameCivilDay(at, _day);
    final ink = theme.colorScheme.onSurface;
    final label = theme.textTheme.labelLarge;

    return GlassSheet(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        AppSpacing.sheetTop,
        AppSpacing.screenH,
        0,
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_saveFailed) ...[
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.expenseSaveError,
                style: theme.textTheme.bodyMedium?.copyWith(color: ink),
              ),
            ),
            const SizedBox(height: 8),
          ],
          ElevatedButton(
            onPressed: _saving || value == null || _tooLarge ? null : _save,
            child: BusyButtonChild(
              busy: _saving,
              label: Text(l10n.expenseSave),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              _editing == null ? l10n.expenseSheetTitle : l10n.expenseEditTitle,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(l10n.expenseSheetSubtitle, style: theme.textTheme.bodySmall),
          const SizedBox(height: 16),
          Text(l10n.expenseAmountLabel, style: label),
          const SizedBox(height: 6),
          Semantics(
            label: l10n.expenseAmountLabel,
            child: TextField(
              controller: _amount,
              focusNode: _amountFocus,
              autofocus: _editing == null,
              scrollPadding: lumenSheetFieldScrollPadding,
              keyboardType: TextInputType.numberWithOptions(
                decimal: digits > 0,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                LengthLimitingTextInputFormatter(15),
              ],
              onChanged: (_) => setState(() {}),
              decoration: _decoration(expenseAmountInput(0, _locale), isDark)
                  .copyWith(
                    prefixText: symbolFirst ? '${money.currencySymbol} ' : null,
                    suffixText: symbolFirst ? null : money.currencySymbol,
                    // Mostra como o texto foi lido antes de salvar: "1.299"
                    // é mil duzentos e noventa e nove.
                    helperText: value == null
                        ? ' '
                        : l10n.expenseAmountPreview(money.format(value)),
                    helperMaxLines: 2,
                    errorText: _tooLarge
                        ? l10n.expenseAmountTooLarge(
                            money.format(maxExpenseAmount),
                          )
                        : null,
                    errorMaxLines: 2,
                  ),
            ),
          ),
          const SizedBox(height: 12),
          Text(l10n.expenseDayLabel, style: label),
          const SizedBox(height: 2),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              GlassChoiceChip(
                label: l10n.expenseDayToday,
                selected: _day == _today,
                onTap: () => _setDay(_today),
              ),
              GlassChoiceChip(
                label: l10n.expenseDayYesterday,
                selected: _day == _yesterday,
                onTap: () => _setDay(_yesterday),
              ),
              GlassChoiceChip(
                label: otherDay
                    ? DateFormat.yMMMEd(_locale).format(_day)
                    : l10n.expenseDayOther,
                selected: otherDay,
                onTap: _pickDay,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(l10n.expenseTimeLabel, style: label),
          const SizedBox(height: 2),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              GlassChoiceChip(
                label: l10n.expenseTimeNone,
                selected: at == null,
                onTap: _clearTime,
              ),
              GlassChoiceChip(
                label: at == null
                    ? l10n.expenseTimePick
                    : DateFormat.Hm(_locale).format(at),
                selected: at != null,
                onTap: _pickTime,
              ),
            ],
          ),
          if (_futureTime || nightAfter)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _futureTime
                      ? l10n.expenseTimeFuture
                      : l10n.expenseNightNote(
                          DateFormat.MMMMd(_locale).format(at!),
                          DateFormat.MMMMd(_locale).format(_day),
                        ),
                  style: theme.textTheme.bodySmall?.copyWith(color: ink),
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(l10n.expenseTitleLabel, style: label),
          const SizedBox(height: 6),
          Semantics(
            label: l10n.expenseTitleLabel,
            child: TextField(
              controller: _title,
              focusNode: _titleFocus,
              scrollPadding: lumenSheetFieldScrollPadding,
              textCapitalization: TextCapitalization.sentences,
              decoration: _decoration(l10n.expenseTitleHint, isDark),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.expensePrivacyNote,
            style: TextStyle(
              fontSize: kMinBodySecondary,
              color: AppColors.mutedText(isDark),
            ),
          ),
          if (_editing != null) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              style: TextButton.styleFrom(
                minimumSize: const Size(0, kMinTapTarget),
                padding: const EdgeInsets.only(right: 12),
                foregroundColor: ink,
              ),
              onPressed: _saving ? null : _delete,
              icon: const Icon(AppIcons.delete, size: 20),
              label: Text(l10n.expenseDelete),
            ),
          ],
        ],
      ),
    );
  }
}

/// Bloco do Dia: total do mês, últimas compras, anotar e ver todos.
class ExpenseSummary extends ConsumerWidget {
  const ExpenseSummary({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = ref.watch(appLocalizationsProvider);
    final money = expenseCurrency(l10n.localeName);
    final expensesAsync = ref.watch(expensesProvider);

    return expensesAsync.when(
      loading: () => const FormSkeleton(),
      error: (err, _) => Text(l10n.errorWithDetails('$err')),
      data: (all) {
        final total = expensesTotalForMonth(all, ref.watch(lumenTodayProvider));
        final recent = [
          for (final e in all)
            if (e.status == ExpenseStatus.purchased) e,
        ]..sort(compareExpensesRecentFirst);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              recent.isEmpty
                  ? l10n.expenseEmpty
                  : l10n.expenseMonthTotal(money.format(total)),
              style: theme.textTheme.bodyMedium,
            ),
            for (final e in recent.take(3))
              ExpenseRow(
                expense: e,
                showDay: true,
                onTap: () => ExpenseSheet.show(context, expense: e),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, kMinTapTarget),
                    padding: const EdgeInsets.only(right: 12),
                  ),
                  onPressed: () => ExpenseSheet.show(context),
                  icon: const Icon(AppIcons.add, size: 18),
                  label: Text(l10n.expenseAdd),
                ),
                if (recent.isNotEmpty)
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, kMinTapTarget),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ExpensesScreen(),
                      ),
                    ),
                    child: Text(l10n.expenseSeeAll),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}
