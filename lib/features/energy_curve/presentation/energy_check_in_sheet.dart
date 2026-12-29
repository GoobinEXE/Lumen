import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/l10n_labels.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/glass_surface.dart';
import '../../../core/widgets/async_placeholders.dart';
import '../../../core/widgets/glass_choice_chip.dart';
import '../../../core/widgets/glass_toast.dart';
import '../../routine_mood/domain/mood_entry.dart';
import '../../state_of_mind/domain/state_of_mind_labels.dart';
import 'energy_providers.dart';
import 'energy_style.dart';

Future<void> showEnergyCheckInSheet(
  BuildContext context, {
  required MoodEntry entry,
}) => showLumenSheet<void>(
  context: context,
  builder: (_) => EnergyCheckInSheet(entry: entry),
);

/// Detalhes de um check-in, com Editar e Apagar.
class EnergyCheckInSheet extends ConsumerStatefulWidget {
  const EnergyCheckInSheet({super.key, required this.entry});

  final MoodEntry entry;

  @override
  ConsumerState<EnergyCheckInSheet> createState() => _EnergyCheckInSheetState();
}

class _EnergyCheckInSheetState extends ConsumerState<EnergyCheckInSheet> {
  bool _editing = false;
  bool _busy = false;
  late EnergyLevel _energy = widget.entry.energy;
  late FocusState _focus = widget.entry.focus;
  late bool _overload = widget.entry.sensoryOverload;
  late final _note = TextEditingController(text: widget.entry.note);
  final _noteFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _noteFocus.addListener(() {
      final field = _noteFocus.context;
      if (_noteFocus.hasFocus && field != null) {
        lumenEnsureSheetFieldVisible(field);
      }
    });
  }

  @override
  void dispose() {
    _note.dispose();
    _noteFocus.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<bool> Function(ProviderContainer container) change,
    String done,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    HapticFeedback.lightImpact();
    final l10n = ref.read(appLocalizationsProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    var ok = false;
    try {
      ok = await change(container);
    } catch (e) {
      debugPrint('[EnergyFocus] mudança no check-in: $e');
    }
    if (!mounted) return;
    showGlassToast(navigator.context, ok ? done : l10n.energyFocusChangeError);
    if (ok) {
      navigator.pop();
    } else {
      setState(() => _busy = false);
    }
  }

  Future<void> _delete(AppLocalizations l10n) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l10n.energyFocusDeleteTitle),
        content: Text(l10n.energyFocusDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(l10n.cancelButton),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(l10n.energyFocusDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(
      (container) => deleteCheckIn(container, widget.entry),
      l10n.energyFocusDeleted,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = ref.watch(appLocalizationsProvider);
    final entry = widget.entry;
    final locale = l10n.localeName;

    return GlassSheet(
      footer: _editing
          ? SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _busy
                    ? null
                    : () => _run(
                        (container) => editCheckIn(
                          container,
                          entry,
                          energy: _energy,
                          focus: _focus,
                          sensoryOverload: _overload,
                          note: _note.text,
                        ),
                        l10n.energyFocusEditSaved,
                      ),
                child: BusyButtonChild(
                  busy: _busy,
                  label: Text(l10n.saveButton),
                ),
              ),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              _editing
                  ? l10n.energyFocusEditTitle
                  : capitalize(
                      l10n.homeEntryOnDate(
                        DateFormat.MMMEd(locale).format(entry.day),
                        DateFormat.Hm(locale).format(entry.timestamp),
                      ),
                    ),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (_editing) ..._form(theme, l10n) else ..._details(theme, l10n),
        ],
      ),
    );
  }

  List<Widget> _details(ThemeData theme, AppLocalizations l10n) {
    final entry = widget.entry;
    final ink = theme.colorScheme.onSurface;
    final words = [
      for (final id in entry.emotionLabels)
        StateOfMindLabels.label(id, l10n.localeName),
    ];
    return [
      for (final (label, value) in [
        (l10n.energyFocusMood, entry.valenceLabel(l10n)),
        (l10n.energyCurveLegendEnergy, entry.energy.label(l10n)),
        (l10n.energyCurveLegendFocus, entry.focus.label(l10n)),
        if (words.isNotEmpty) (l10n.energyFocusWords, words.join(', ')),
        if (entry.intakeTags.isNotEmpty)
          (
            l10n.energyFocusIntake,
            [
              for (final tag in entry.intakeTags)
                switch (tag) {
                  IntakeTag.caffeine => l10n.checkInCaffeineChip,
                  IntakeTag.alcohol => l10n.checkInAlcoholChip,
                },
            ].join(', '),
          ),
        if (entry.note?.trim().isNotEmpty ?? false)
          (l10n.energyFocusNote, entry.note!.trim()),
      ])
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.bodySmall),
                Text(value, style: theme.textTheme.bodyLarge),
              ],
            ),
          ),
        ),
      for (final text in [
        if (entry.sensoryOverload) l10n.sensoryOverloadChip,
        if (entry.tookMedication) l10n.tookMedicationChip,
      ])
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            children: [
              const Icon(AppIcons.check, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
            ],
          ),
        ),
      const SizedBox(height: 20),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(foregroundColor: ink),
        onPressed: _busy ? null : () => setState(() => _editing = true),
        icon: const Icon(AppIcons.edit, size: 18),
        label: Text(l10n.energyFocusEdit),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(foregroundColor: ink),
        onPressed: _busy ? null : () => _delete(l10n),
        icon: const Icon(AppIcons.delete, size: 18),
        label: Text(l10n.energyFocusDelete),
      ),
    ];
  }

  List<Widget> _form(ThemeData theme, AppLocalizations l10n) {
    Widget group(String title, List<Widget> chips) => Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 6, children: chips),
        ],
      ),
    );
    return [
      const SizedBox(height: 4),
      Text(l10n.energyFocusEditHint, style: theme.textTheme.bodySmall),
      group(l10n.energyCurveLegendEnergy, [
        for (final level in EnergyLevel.values)
          GlassChoiceChip(
            label: level.label(l10n),
            selected: _energy == level,
            onTap: () => setState(() => _energy = level),
          ),
      ]),
      group(l10n.energyCurveLegendFocus, [
        for (final state in FocusState.values)
          GlassChoiceChip(
            label: state.label(l10n),
            selected: _focus == state,
            onTap: () => setState(() => _focus = state),
          ),
      ]),
      group(l10n.sensoryOverloadChip, [
        for (final (value, label) in [
          (true, l10n.energyFocusFilterWith),
          (false, l10n.energyFocusFilterWithout),
        ])
          GlassChoiceChip(
            label: label,
            selected: _overload == value,
            onTap: () => setState(() => _overload = value),
          ),
      ]),
      const SizedBox(height: 16),
      TextField(
        controller: _note,
        focusNode: _noteFocus,
        maxLines: 2,
        scrollPadding: lumenSheetFieldScrollPadding,
        decoration: InputDecoration(
          labelText: l10n.energyFocusNote,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.card,
            vertical: 12,
          ),
        ),
      ),
    ];
  }
}
