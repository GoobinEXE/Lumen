import 'medication.dart';

/// Remédio local que já usa o conceito Apple [appleConceptId], ignorando o
/// remédio [exceptId] (o que está sendo editado). Um conceito casa com um
/// remédio só; senão a mesma dose do app Saúde entraria em dois cards.
Medication? medicationUsingConcept(
  List<Medication> medications,
  String appleConceptId, {
  String? exceptId,
}) {
  for (final medication in medications) {
    if (medication.id == exceptId) continue;
    if (medication.appleConceptId == appleConceptId) return medication;
  }
  return null;
}

/// Origem depois de mudar o vínculo: ligado ao app Saúde vira `linked`, sem
/// vínculo volta a `local`. Remédio importado do app Saúde mantém a origem.
MedicationSource sourceAfterLink(
  Medication medication, {
  required bool linked,
}) {
  if (medication.source == MedicationSource.appleHealth && linked) {
    return MedicationSource.appleHealth;
  }
  return linked ? MedicationSource.linked : MedicationSource.local;
}

/// Ícone do remédio a partir da forma que o app Saúde informa.
String shapeIconForHealthForm(String? form) {
  final value = form?.toLowerCase() ?? '';
  if (value.contains('tablet')) return 'tablet';
  if (value.contains('drop')) return 'drop';
  if (value.contains('liquid')) return 'liquid';
  return 'capsule';
}
