import 'package:noa/l10n/app_localizations.dart';

import '../../profile/domain/care_context.dart';
import '../../profile/presentation/profile_labels.dart';

/// Linhas do acompanhamento para o cabeçalho do PDF e do WhatsApp.
///
/// Só sai o que a pessoa preencheu, sempre marcado como informado por ela.
/// A anotação é íntima: some quando [hideIntimateNotes] está ligado.
List<String> careContextExportLines(
  CareContext care,
  AppLocalizations l10n, {
  required bool hideIntimateNotes,
}) {
  final declared = care.declaredNeurodivergences;
  final presentation = care.visiblePresentation;
  final details = <String>[
    if (declared.isNotEmpty)
      l10n.exportNeurodivergences(
        declared.map((n) => neurodivergenceLabel(l10n, n)).join(', '),
      ),
    if (care.status != null)
      l10n.exportCareStatus(careStatusLabel(l10n, care.status!)),
    if (presentation != null)
      l10n.exportCarePresentation(carePresentationLabel(l10n, presentation)),
    if (care.sinceYear != null) l10n.profileCareSinceValue(care.sinceYear!),
  ];
  final note = hideIntimateNotes ? null : care.trimmedNote;
  if (details.isEmpty && note == null) return const [];
  return [
    l10n.exportCareHeading,
    if (details.isNotEmpty) details.join(' · '),
    if (note != null) l10n.exportCareNote(note),
  ];
}
