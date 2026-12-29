enum MedicationLogSource { lumen, appleHealth }

/// Registro de dose tomada, adiada ou pulada
class MedicationLog {
  final String id;
  final String medicationId;
  final String medicationName;
  final DateTime scheduledTime;
  final DateTime? takenAt;
  final bool skipped;
  final String? skipReason;
  final DateTime? snoozedUntil;
  final MedicationLogSource source;

  /// Quando a pessoa tocou em "Vou tomar" no aviso. A dose segue sem
  /// [takenAt] até a confirmação.
  final DateTime? acknowledgedAt;

  const MedicationLog({
    required this.id,
    required this.medicationId,
    required this.medicationName,
    required this.scheduledTime,
    this.takenAt,
    this.skipped = false,
    this.skipReason,
    this.snoozedUntil,
    this.source = MedicationLogSource.lumen,
    this.acknowledgedAt,
  });

  bool get isTaken => takenAt != null;
  bool get isSnoozed =>
      snoozedUntil != null && snoozedUntil!.isAfter(DateTime.now());
  bool get isPending => !isTaken && !skipped && !isSnoozed;

  /// Tomada ou pulada: não há mais o que lembrar.
  bool get isSettled => isTaken || skipped;

  /// Aviso visto com "Vou tomar" e dose ainda não confirmada.
  bool get awaitsConfirmation => acknowledgedAt != null && !isTaken && !skipped;

  /// Tomada ou pulada no Lumen pode voltar a pendente; a do app Saúde não.
  bool get canUndo =>
      source == MedicationLogSource.lumen && (isTaken || skipped);

  /// A mesma dose, no mesmo horário, sem tomada, pulo, adiamento nem
  /// "Vou tomar".
  MedicationLog resetToPending() => MedicationLog(
    id: id,
    medicationId: medicationId,
    medicationName: medicationName,
    scheduledTime: scheduledTime,
    source: source,
  );

  MedicationLog copyWith({
    String? id,
    String? medicationId,
    String? medicationName,
    DateTime? scheduledTime,
    DateTime? takenAt,
    bool? skipped,
    String? skipReason,
    DateTime? snoozedUntil,
    MedicationLogSource? source,
    DateTime? acknowledgedAt,
  }) {
    return MedicationLog(
      id: id ?? this.id,
      medicationId: medicationId ?? this.medicationId,
      medicationName: medicationName ?? this.medicationName,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      takenAt: takenAt ?? this.takenAt,
      skipped: skipped ?? this.skipped,
      skipReason: skipReason ?? this.skipReason,
      snoozedUntil: snoozedUntil ?? this.snoozedUntil,
      source: source ?? this.source,
      acknowledgedAt: acknowledgedAt ?? this.acknowledgedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'medicationId': medicationId,
      'medicationName': medicationName,
      'scheduledTime': scheduledTime.toIso8601String(),
      'takenAt': takenAt?.toIso8601String(),
      'skipped': skipped,
      'skipReason': skipReason,
      'snoozedUntil': snoozedUntil?.toIso8601String(),
      'source': source.name,
      if (acknowledgedAt != null)
        'acknowledgedAt': acknowledgedAt!.toIso8601String(),
    };
  }

  factory MedicationLog.fromMap(Map<String, dynamic> map) {
    return MedicationLog(
      id: map['id'] as String,
      medicationId: map['medicationId'] as String,
      medicationName: map['medicationName'] as String,
      scheduledTime: DateTime.parse(map['scheduledTime'] as String),
      takenAt: map['takenAt'] != null
          ? DateTime.parse(map['takenAt'] as String)
          : null,
      skipped: map['skipped'] as bool? ?? false,
      skipReason: map['skipReason'] as String?,
      snoozedUntil: map['snoozedUntil'] != null
          ? DateTime.parse(map['snoozedUntil'] as String)
          : null,
      source: MedicationLogSource.values.firstWhere(
        (s) => s.name == map['source'],
        orElse: () => MedicationLogSource.lumen,
      ),
      acknowledgedAt: map['acknowledgedAt'] != null
          ? DateTime.parse(map['acknowledgedAt'] as String)
          : null,
    );
  }
}
