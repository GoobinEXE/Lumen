import '../../../core/notifications/reminder_level.dart';
import 'medication_catalog.dart';

/// Origem do cadastro do medicamento no Lumen.
enum MedicationSource { local, appleHealth, linked }

/// Representa um medicamento cadastrado pelo usuário
class Medication {
  final String id;
  final String name;
  final String dosage;

  /// Chave de ícone: capsule | tablet | liquid | drop
  final String shapeIcon;
  final List<String> scheduledTimes;
  final int totalStock;
  final int remainingStock;
  final int refillWarningThreshold;
  final int durationHours;
  final String instructions;
  final bool active;
  final List<int> daysOfWeek;

  /// Concept ID do medicamento no Apple Health (quando importado/vinculado).
  final String? appleConceptId;

  /// Código RxNorm quando disponível via Apple Health.
  final String? rxNormCode;
  final MedicationSource source;

  /// Nível do aviso de cada dose. Remédio salvo antes do campo lê [ReminderLevel.alarm].
  final ReminderLevel reminderLevel;

  /// Escolha da pessoa sobre confirmar a dose depois do aviso. `null` (remédio
  /// salvo antes do campo ou nunca alterado) segue o nível: ligado no Alarme.
  final bool? confirmDose;

  /// Remédio do catálogo escolhido no cadastro. `null` (salvo antes do campo)
  /// liga pelo nome; vazio é remédio livre escolhido pela pessoa.
  final String? catalogId;

  /// Grupo escolhido para remédio livre. Remédio do catálogo usa o dele.
  final MedicationCategory? category;

  /// Entrada do catálogo deste remédio, ou `null` para remédio livre.
  CatalogMedication? get catalogEntry {
    if (catalogId == null) return matchCatalogByName(name);
    return catalogById(catalogId);
  }

  /// Grupo para mostrar: o do catálogo, o escolhido, ou outro.
  MedicationCategory get effectiveCategory =>
      catalogEntry?.category ?? category ?? MedicationCategory.other;

  EffectModel get effectModel => catalogEntry?.effectModel ?? EffectModel.none;

  /// Duração que vale para a janela. Remédio salvo antes do catálogo com a
  /// duração que o app preenchia sozinho (10 ou 12 h) usa a da fonte: não foi
  /// escolha da pessoa.
  int get effectDurationHours {
    final base = catalogEntry?.defaultDurationHours;
    if (base == null || catalogId != null) return durationHours;
    return durationHours == 10 || durationHours == 12 ? base : durationHours;
  }

  /// A pessoa mudou a duração da fonte.
  bool get durationAdjusted {
    final base = catalogEntry?.defaultDurationHours;
    return base != null && base != effectDurationHours;
  }

  /// O aviso oferece "Vou tomar" em vez de "Tomar" e, depois, pergunta se a
  /// dose foi tomada. A dose só conta como tomada na confirmação.
  bool get confirmsDose => confirmDose ?? reminderLevel == ReminderLevel.alarm;

  const Medication({
    required this.id,
    required this.name,
    required this.dosage,
    this.shapeIcon = 'capsule',
    required this.scheduledTimes,
    this.totalStock = 30,
    this.remainingStock = 30,
    this.refillWarningThreshold = 5,
    this.durationHours = 10,
    this.instructions = '',
    this.active = true,
    this.daysOfWeek = const [1, 2, 3, 4, 5, 6, 7],
    this.appleConceptId,
    this.rxNormCode,
    this.source = MedicationSource.local,
    this.reminderLevel = ReminderLevel.alarm,
    this.confirmDose,
    this.catalogId,
    this.category,
  });

  bool get needsRefillWarning => remainingStock <= refillWarningThreshold;
  bool get isLinkedToAppleHealth =>
      appleConceptId != null && appleConceptId!.isNotEmpty;

  /// Alias legado.
  String? get healthKitMedicationId => appleConceptId;

  Medication copyWith({
    String? id,
    String? name,
    String? dosage,
    String? shapeIcon,
    List<String>? scheduledTimes,
    int? totalStock,
    int? remainingStock,
    int? refillWarningThreshold,
    int? durationHours,
    String? instructions,
    bool? active,
    List<int>? daysOfWeek,
    String? appleConceptId,
    String? rxNormCode,
    MedicationSource? source,
    ReminderLevel? reminderLevel,
    bool? confirmDose,
    String? catalogId,
    MedicationCategory? category,
    bool clearCategory = false,
    bool clearAppleLink = false,
  }) {
    return Medication(
      id: id ?? this.id,
      name: name ?? this.name,
      dosage: dosage ?? this.dosage,
      shapeIcon: shapeIcon ?? this.shapeIcon,
      scheduledTimes: scheduledTimes ?? this.scheduledTimes,
      totalStock: totalStock ?? this.totalStock,
      remainingStock: remainingStock ?? this.remainingStock,
      refillWarningThreshold:
          refillWarningThreshold ?? this.refillWarningThreshold,
      durationHours: durationHours ?? this.durationHours,
      instructions: instructions ?? this.instructions,
      active: active ?? this.active,
      daysOfWeek: daysOfWeek ?? this.daysOfWeek,
      appleConceptId: clearAppleLink
          ? null
          : appleConceptId ?? this.appleConceptId,
      rxNormCode: clearAppleLink ? null : rxNormCode ?? this.rxNormCode,
      source: source ?? this.source,
      reminderLevel: reminderLevel ?? this.reminderLevel,
      confirmDose: confirmDose ?? this.confirmDose,
      catalogId: catalogId ?? this.catalogId,
      category: clearCategory ? null : category ?? this.category,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'dosage': dosage,
      'shapeIcon': shapeIcon,
      'scheduledTimes': scheduledTimes,
      'totalStock': totalStock,
      'remainingStock': remainingStock,
      'refillWarningThreshold': refillWarningThreshold,
      'durationHours': durationHours,
      'instructions': instructions,
      'active': active,
      'daysOfWeek': daysOfWeek,
      if (appleConceptId != null) 'appleConceptId': appleConceptId,
      // Compatibilidade com persistência antiga.
      if (appleConceptId != null) 'healthKitMedicationId': appleConceptId,
      if (rxNormCode != null) 'rxNormCode': rxNormCode,
      'source': source.name,
      'reminderLevel': reminderLevel.storageKey,
      if (confirmDose != null) 'confirmDose': confirmDose,
      if (catalogId != null) 'catalogId': catalogId,
      if (category != null) 'category': category!.name,
    };
  }

  factory Medication.fromMap(Map<String, dynamic> map) {
    final legacyEmoji = map['shapeEmoji'] as String?;
    String icon = map['shapeIcon'] as String? ?? 'capsule';
    if (legacyEmoji != null && map['shapeIcon'] == null) {
      if (legacyEmoji.contains('⚪') || legacyEmoji == 'tablet') {
        icon = 'tablet';
      } else if (legacyEmoji.contains('🧴') || legacyEmoji == 'liquid') {
        icon = 'liquid';
      } else if (legacyEmoji.contains('💧') || legacyEmoji == 'drop') {
        icon = 'drop';
      } else {
        icon = 'capsule';
      }
    }

    final concept =
        map['appleConceptId'] as String? ??
        map['healthKitMedicationId'] as String?;

    return Medication(
      id: map['id'] as String,
      name: map['name'] as String,
      dosage: map['dosage'] as String,
      shapeIcon: icon,
      scheduledTimes: (map['scheduledTimes'] as List<dynamic>)
          .map((e) => e.toString())
          .toList(),
      totalStock: map['totalStock'] as int? ?? 30,
      remainingStock: map['remainingStock'] as int? ?? 30,
      refillWarningThreshold: map['refillWarningThreshold'] as int? ?? 5,
      durationHours: map['durationHours'] as int? ?? 10,
      instructions: map['instructions'] as String? ?? '',
      active: map['active'] as bool? ?? true,
      daysOfWeek:
          (map['daysOfWeek'] as List<dynamic>?)
              ?.map((e) => e as int)
              .toList() ??
          const [1, 2, 3, 4, 5, 6, 7],
      appleConceptId: concept,
      rxNormCode: map['rxNormCode'] as String?,
      source: MedicationSource.values.firstWhere(
        (s) => s.name == map['source'],
        orElse: () => concept != null && concept.isNotEmpty
            ? MedicationSource.appleHealth
            : MedicationSource.local,
      ),
      reminderLevel: ReminderLevel.fromStorage(
        map['reminderLevel'] as String?,
        fallback: ReminderLevel.alarm,
      ),
      confirmDose: map['confirmDose'] as bool?,
      catalogId: map['catalogId'] as String?,
      category: MedicationCategory.values
          .where((c) => c.name == map['category'])
          .firstOrNull,
    );
  }
}
