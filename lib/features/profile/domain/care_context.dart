/// Como a pessoa descreve o próprio acompanhamento. O Lumen só guarda o que
/// ela informa: não infere, não sugere e não diagnostica nada.
enum CareStatus {
  /// Diagnóstico dado por profissional, segundo a pessoa.
  diagnosed,

  /// Em avaliação com profissional.
  inEvaluation;

  static CareStatus? fromName(Object? value) {
    for (final v in values) {
      if (v.name == value) return v;
    }
    return null;
  }
}

/// Apresentação informada pelo profissional, segundo a pessoa.
enum CarePresentation {
  inattentive,
  hyperactive,
  combined,
  notSure;

  static CarePresentation? fromName(Object? value) {
    for (final v in values) {
      if (v.name == value) return v;
    }
    return null;
  }
}

/// Bloco "Seu acompanhamento" do Perfil. Tudo opcional; vazio = não informado.
class CareContext {
  const CareContext({this.status, this.presentation, this.sinceYear, this.note});

  static const CareContext empty = CareContext();

  /// Ano mais antigo aceito em [sinceYear].
  static const int minYear = 1950;

  final CareStatus? status;
  final CarePresentation? presentation;
  final int? sinceYear;

  /// Anotação livre para o profissional. É íntima: sai do export quando
  /// "Ocultar notas íntimas" está ligado.
  final String? note;

  String? get trimmedNote {
    final value = note?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  bool get isEmpty =>
      status == null &&
      presentation == null &&
      sinceYear == null &&
      trimmedNote == null;

  /// Ano aceito: entre [minYear] e o ano atual.
  static bool isValidYear(int year, {DateTime? now}) {
    final current = (now ?? DateTime.now()).year;
    return year >= minYear && year <= current;
  }

  CareContext copyWith({
    CareStatus? status,
    CarePresentation? presentation,
    int? sinceYear,
    String? note,
    bool clearStatus = false,
    bool clearPresentation = false,
    bool clearSinceYear = false,
    bool clearNote = false,
  }) {
    return CareContext(
      status: clearStatus ? null : (status ?? this.status),
      presentation:
          clearPresentation ? null : (presentation ?? this.presentation),
      sinceYear: clearSinceYear ? null : (sinceYear ?? this.sinceYear),
      note: clearNote ? null : (note ?? this.note),
    );
  }

  Map<String, dynamic> toMap() => {
    'status': status?.name,
    'presentation': presentation?.name,
    'sinceYear': sinceYear,
    'note': trimmedNote,
  };

  factory CareContext.fromMap(Object? raw) {
    if (raw is! Map) return empty;
    final map = Map<String, dynamic>.from(raw);
    final year = (map['sinceYear'] as num?)?.toInt();
    return CareContext(
      status: CareStatus.fromName(map['status']),
      presentation: CarePresentation.fromName(map['presentation']),
      sinceYear: year != null && year >= minYear ? year : null,
      note: map['note'] as String?,
    );
  }
}
