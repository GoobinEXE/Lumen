import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/widgets/async_placeholders.dart';
import 'day_cards.dart';

/// Gaveta de Fechamento e pauta: como o dia fechou e o que levar para a
/// sessão. Cada Salvar vira um card do dia com a hora.
class RoutineNotesSheet extends ConsumerStatefulWidget {
  const RoutineNotesSheet({super.key});

  /// Devolve `true` quando a nota foi salva.
  static Future<bool?> show(BuildContext context) {
    return showLumenSheet<bool>(
      context: context,
      builder: (context) => const RoutineNotesSheet(),
    );
  }

  @override
  ConsumerState<RoutineNotesSheet> createState() => _RoutineNotesSheetState();
}

class _RoutineNotesSheetState extends ConsumerState<RoutineNotesSheet> {
  final TextEditingController _reflection = TextEditingController();
  final TextEditingController _notes = TextEditingController();
  final FocusNode _reflectionFocus = FocusNode();
  final FocusNode _notesFocus = FocusNode();
  bool _saving = false;

  bool get _hasText =>
      _reflection.text.trim().isNotEmpty || _notes.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    for (final node in [_reflectionFocus, _notesFocus]) {
      node.addListener(() {
        if (!node.hasFocus) return;
        final fieldContext = node.context;
        if (fieldContext != null) lumenEnsureSheetFieldVisible(fieldContext);
      });
    }
  }

  @override
  void dispose() {
    _reflection.dispose();
    _notes.dispose();
    _reflectionFocus.dispose();
    _notesFocus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_hasText) return;
    setState(() => _saving = true);
    HapticFeedback.lightImpact();
    await saveRoutineNote(
      ref,
      eveningReflection: _reflection.text,
      therapistNotes: _notes.text,
    );
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Widget _field({
    required String label,
    required String hint,
    required TextEditingController controller,
    required FocusNode focusNode,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelLarge),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          focusNode: focusNode,
          scrollPadding: lumenSheetFieldScrollPadding,
          onChanged: (_) => setState(() {}),
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(
            hintText: hint,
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
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = ref.watch(appLocalizationsProvider);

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
          onPressed: _saving || !_hasText ? null : _save,
          child: BusyButtonChild(
            busy: _saving,
            label: Text(l10n.routineNotesSaveButton),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.routineNotesTitle,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(l10n.routineNotesSubtitle, style: theme.textTheme.bodySmall),
          const SizedBox(height: 16),
          _field(
            label: l10n.eveningReflectionTitle,
            hint: l10n.eveningReflectionHint,
            controller: _reflection,
            focusNode: _reflectionFocus,
          ),
          const SizedBox(height: 16),
          _field(
            label: l10n.therapistNotesTitle,
            hint: l10n.therapistNotesHint,
            controller: _notes,
            focusNode: _notesFocus,
          ),
        ],
      ),
    );
  }
}
