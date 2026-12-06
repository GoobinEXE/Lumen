import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../../core/localization/locale_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/responsive.dart';
import '../../../../core/widgets/glass_chip.dart';
import '../../domain/medication_catalog.dart';

/// Quadro abaixo do nome no cadastro: como o remédio do catálogo age e de
/// onde vêm os números, ou, para remédio livre, o aviso de que não há dado
/// de efeito e a escolha do grupo.
class CatalogInfoPanel extends ConsumerWidget {
  const CatalogInfoPanel({
    super.key,
    required this.entry,
    required this.suggestion,
    required this.category,
    required this.onCategory,
    required this.onUseFree,
    required this.onUseCatalog,
  });

  /// Remédio do catálogo em uso; `null` é remédio livre.
  final CatalogMedication? entry;

  /// Remédio do catálogo que o nome indica quando a pessoa escolheu livre.
  final CatalogMedication? suggestion;
  final MedicationCategory? category;
  final ValueChanged<MedicationCategory?> onCategory;
  final VoidCallback onUseFree;
  final ValueChanged<CatalogMedication> onUseCatalog;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(appLocalizationsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = AppColors.mutedText(isDark);
    final body = TextStyle(fontSize: kMinBodySecondary, height: 1.4);
    final small = TextStyle(
      fontSize: kMinBodySecondary,
      height: 1.4,
      color: muted,
    );
    final current = entry;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(AppRadii.input),
      ),
      child: current == null
          ? _free(context, l10n, body, small)
          : _catalog(l10n, current, body, small),
    );
  }

  Widget _catalog(
    AppLocalizations l10n,
    CatalogMedication current,
    TextStyle body,
    TextStyle small,
  ) {
    final dose = current.doseProfile;
    final continuous = current.continuousProfile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${current.displayName} · ${current.ingredient}',
          style: body.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 2),
        Text(categoryLabel(l10n, current.category), style: small),
        const SizedBox(height: 6),
        if (dose != null) ...[
          Text(doseSummary(l10n, dose), style: body),
          if (dose.foodDelay != null)
            Text(
              l10n.catalogFoodNote(formatEffectDuration(l10n, dose.foodDelay!)),
              style: small,
            ),
        ],
        if (continuous != null)
          Text(
            '${l10n.catalogContinuousIntro} '
            '${continuousNoteText(l10n, continuous.note)}',
            style: body,
          ),
        if (current.instruction != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              catalogInstructionText(l10n, current.instruction!),
              style: body.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        const SizedBox(height: 4),
        Text(l10n.catalogSource(current.source), style: small),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, kMinTapTarget),
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              onUseFree();
            },
            child: Text(l10n.catalogUseFree),
          ),
        ),
      ],
    );
  }

  Widget _free(
    BuildContext context,
    AppLocalizations l10n,
    TextStyle body,
    TextStyle small,
  ) {
    final hint = suggestion;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.freeMedicationNote, style: body),
        const SizedBox(height: 10),
        Text(
          l10n.medCategoryLabel,
          style: small.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final value in const [
              MedicationCategory.adhd,
              MedicationCategory.mood,
              MedicationCategory.sleep,
              MedicationCategory.other,
            ])
              GlassChip(
                label: categoryLabel(l10n, value),
                selected: category == value,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onCategory(category == value ? null : value);
                },
              ),
          ],
        ),
        if (hint != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, kMinTapTarget),
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                onUseCatalog(hint);
              },
              child: Text(l10n.catalogUseCatalog(hint.displayName)),
            ),
          ),
      ],
    );
  }
}

/// Nome do grupo do remédio.
String categoryLabel(AppLocalizations l10n, MedicationCategory category) {
  switch (category) {
    case MedicationCategory.adhdStimulant:
      return l10n.medCategoryAdhdStimulant;
    case MedicationCategory.adhdNonStimulant:
      return l10n.medCategoryAdhdNonStimulant;
    case MedicationCategory.adhd:
      return l10n.medCategoryAdhd;
    case MedicationCategory.mood:
      return l10n.medCategoryMood;
    case MedicationCategory.sleep:
      return l10n.medCategorySleep;
    case MedicationCategory.other:
      return l10n.medCategoryOther;
  }
}

/// Instrução de uso da bula.
String catalogInstructionText(
  AppLocalizations l10n,
  CatalogInstruction instruction,
) {
  switch (instruction) {
    case CatalogInstruction.afterFoodBeforeBed:
      return l10n.catalogInstructionAfterFoodBeforeBed;
    case CatalogInstruction.rightBeforeBed:
      return l10n.catalogInstructionRightBeforeBed;
  }
}

/// "30 min", "1,5 h", "13 h" no idioma do app.
String formatEffectDuration(AppLocalizations l10n, Duration duration) {
  final minutes = duration.inMinutes;
  if (minutes < 60) return l10n.effectMinutes(minutes);
  final hours = minutes / 60;
  final whole = hours == hours.roundToDouble();
  final text = whole
      ? hours.round().toString()
      : hours
            .toStringAsFixed(1)
            .replaceAll('.', l10n.localeName.startsWith('en') ? '.' : ',');
  return l10n.effectHours(text);
}

/// O que a fonte diz sobre o tempo de resposta do remédio de uso contínuo.
String continuousNoteText(AppLocalizations l10n, ContinuousNote note) {
  switch (note) {
    case ContinuousNote.maximalResponse4to6Weeks:
      return l10n.continuousNoteMaximal4to6;
    case ContinuousNote.fullEffect4WeeksOrMore:
      return l10n.continuousNoteFull4OrMore;
    case ContinuousNote.startsIn2GrowsTo24Weeks:
      return l10n.continuousNoteGrowsTo24;
    case ContinuousNote.steadyLevelIn8Days:
      return l10n.continuousNoteSteady8Days;
  }
}

/// Resumo do perfil por dose: só o que a fonte informa.
String doseSummary(AppLocalizations l10n, DoseEffectProfile profile) {
  String time(Duration value) => formatEffectDuration(l10n, value);
  final first = profile.peaks.first;
  final last = profile.peaks.last;
  final onset = profile.onset;
  final duration = profile.duration;
  return [
    if (onset != null) l10n.catalogOnset(time(onset)),
    if (profile.peaks.length > 1)
      l10n.catalogPeakTwo(
        time(first.at ?? first.start),
        time(last.at ?? last.start),
      )
    else if (first.at != null)
      l10n.catalogPeakAt(time(first.at!))
    else
      l10n.catalogPeakBetween(time(first.start), time(first.end)),
    if (duration != null)
      l10n.catalogDuration(time(duration))
    else
      l10n.catalogDurationUnknown,
  ].join(' ');
}
