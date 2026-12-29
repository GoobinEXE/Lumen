import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/widgets/async_placeholders.dart';
import '../../../core/widgets/glass_choice_chip.dart';
import '../domain/unstuck_context.dart';
import '../domain/unstuck_own_steps.dart';
import 'unstuck_copy.dart';
import 'unstuck_providers.dart';

/// Gaveta de Ajustes em que a pessoa escreve os passos 1 e 2 de cada situação
/// do Des-Trava. O passo do Lumen aparece como dica no campo vazio.
class UnstuckStepsSheet extends ConsumerStatefulWidget {
  const UnstuckStepsSheet({super.key});

  /// Devolve `true` quando os passos foram salvos.
  static Future<bool?> show(BuildContext context) {
    return showLumenSheet<bool>(
      context: context,
      builder: (context) => const UnstuckStepsSheet(),
    );
  }

  @override
  ConsumerState<UnstuckStepsSheet> createState() => _UnstuckStepsSheetState();
}

typedef _Fields = ({TextEditingController first, TextEditingController second});

class _UnstuckStepsSheetState extends ConsumerState<UnstuckStepsSheet> {
  /// Um par de campos por situação: trocar de chip não perde o que foi
  /// digitado, e o Salvar grava todas de uma vez.
  late final Map<UnstuckContext, _Fields> _fields;
  late final Map<UnstuckContext, UnstuckOwnSteps> _saved;
  final _firstFocus = FocusNode();
  final _secondFocus = FocusNode();
  UnstuckContext _context = UnstuckContext.starting;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _saved = ref.read(unstuckOwnStepsProvider);
    _fields = {
      for (final context in UnstuckContext.values)
        context: (
          first: TextEditingController(text: _saved[context]?.first),
          second: TextEditingController(text: _saved[context]?.second),
        ),
    };
    for (final node in [_firstFocus, _secondFocus]) {
      node.addListener(() {
        if (!node.hasFocus) return;
        final fieldContext = node.context;
        if (fieldContext != null) lumenEnsureSheetFieldVisible(fieldContext);
      });
    }
  }

  @override
  void dispose() {
    for (final fields in _fields.values) {
      fields.first.dispose();
      fields.second.dispose();
    }
    _firstFocus.dispose();
    _secondFocus.dispose();
    super.dispose();
  }

  UnstuckOwnSteps _draft(UnstuckContext context) {
    final fields = _fields[context]!;
    return UnstuckOwnSteps(
      first: fields.first.text,
      second: fields.second.text,
    );
  }

  bool get _changed => UnstuckContext.values.any(
    (context) => _draft(context) != (_saved[context] ?? UnstuckOwnSteps()),
  );

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    HapticFeedback.lightImpact();
    await ref.read(unstuckStepsRepositoryProvider).save({
      for (final context in UnstuckContext.values) context: _draft(context),
    });
    ref.invalidate(unstuckOwnStepsProvider);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  /// Só esvazia os campos da situação aberta. Nada é gravado até o Salvar.
  void _restore() {
    HapticFeedback.selectionClick();
    setState(() {
      _fields[_context]!.first.clear();
      _fields[_context]!.second.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final l10n = ref.watch(appLocalizationsProvider);
    final lumenSteps = lumenUnstuckSteps(l10n, _context);
    final fields = _fields[_context]!;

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
          onPressed: _saving || !_changed ? null : _save,
          child: BusyButtonChild(busy: _saving, label: Text(l10n.saveButton)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.unstuckStepsSettingsTitle,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(l10n.unstuckStepsEditorHint, style: theme.textTheme.bodySmall),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              for (final option in UnstuckContext.values)
                GlassChoiceChip(
                  label: option.label(l10n),
                  selected: option == _context,
                  onTap: () => setState(() => _context = option),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _field(
            l10n,
            label: l10n.unstuckStepsFirstLabel,
            hint: lumenSteps[0].instruction,
            controller: fields.first,
            focusNode: _firstFocus,
            action: TextInputAction.next,
          ),
          const SizedBox(height: 16),
          _field(
            l10n,
            label: l10n.unstuckStepsSecondLabel,
            hint: lumenSteps[1].instruction,
            controller: fields.second,
            focusNode: _secondFocus,
            action: TextInputAction.done,
          ),
          const SizedBox(height: 8),
          Text(
            l10n.unstuckStepsEditorEmptyNote,
            style: TextStyle(fontSize: kMinBodySecondary, color: muted),
          ),
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, kMinTapTarget),
              // Texto na mesma margem dos campos.
              padding: const EdgeInsets.only(right: 12),
              foregroundColor: theme.colorScheme.onSurface,
            ),
            onPressed: _draft(_context).isEmpty ? null : _restore,
            child: Text(l10n.unstuckStepsRestore),
          ),
        ],
      ),
    );
  }

  Widget _field(
    AppLocalizations l10n, {
    required String label,
    required String hint,
    required TextEditingController controller,
    required FocusNode focusNode,
    required TextInputAction action,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Text(label, style: theme.textTheme.labelLarge)),
        const SizedBox(height: 6),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            scrollPadding: lumenSheetFieldScrollPadding,
            textCapitalization: TextCapitalization.sentences,
            // Um passo é uma frase: o Enter segue adiante, não quebra linha.
            keyboardType: TextInputType.text,
            textInputAction: action,
            minLines: 2,
            maxLines: 4,
            maxLength: UnstuckOwnSteps.maxLength,
            buildCounter:
                (
                  context, {
                  required currentLength,
                  required isFocused,
                  required maxLength,
                }) => currentLength < UnstuckOwnSteps.maxLength - 20
                ? null
                : Text('$currentLength/$maxLength'),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: hint,
              hintMaxLines: 4,
              hintStyle: TextStyle(
                fontSize: 13,
                color: AppColors.mutedText(isDark),
              ),
              filled: true,
              fillColor: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.04),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.input),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
