import 'package:noa/features/therapist_export/domain/export_adherence.dart';
import 'package:noa/l10n/app_localizations.dart';

/// Contagem de um remédio em texto: tomadas sempre; puladas e sem registro só
/// quando existem.
String describeDoseAdherence(AppLocalizations l10n, DoseAdherence dose) {
  return [
    l10n.exportDoseTaken(dose.taken, dose.total),
    if (dose.skipped > 0) l10n.exportDoseSkipped(dose.skipped),
    if (dose.unmarked > 0) l10n.exportDoseUnmarked(dose.unmarked),
  ].join(' · ');
}
