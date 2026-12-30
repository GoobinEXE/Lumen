import 'neurodivergence.dart';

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

/// Apresentação do TDAH informada pelo profissional, segundo a pessoa. Só
/// vale quando TDAH está entre as neurodivergências marcadas.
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
  const CareContext({
    this.neurodivergenceAnswer,
    this.neurodivergences = const {},
    this.status,
    this.presentation,
    this.sinceYear,
    this.note,
  });

  static const CareContext empty = CareContext();

  /// Ano mais antigo aceito em [sinceYear].
  static const int minYear = 1950;

  /// Resposta a "Você tem alguma neurodivergência?"; nulo = não respondeu.
  final NeurodivergenceAnswer? neurodivergenceAnswer;

  /// Marcadas pela pessoa. Valem só quando a resposta abre a lista: use
  /// [declaredNeurodivergences].
  final Set<Neurodivergence> neurodivergences;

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

  /// Neurodivergências que contam: vazio quando a resposta é "não",
  /// "prefiro não dizer" ou não houve resposta.
  Set<Neurodivergence> get declaredNeurodivergences =>
      neurodivergenceAnswer?.opensList == true ? neurodivergences : const {};

  /// Apresentação do TDAH que aparece na tela e no export. Perfil salvo antes
  /// da pergunta de neurodivergência (resposta nula) mantém o que tinha.
  CarePresentation? get visiblePresentation {
    if (presentation == null) return null;
    if (neurodivergenceAnswer == null) return presentation;
    return declaredNeurodivergences.contains(Neurodivergence.adhd)
        ? presentation
        : null;
  }

  bool get isEmpty =>
      neurodivergenceAnswer == null &&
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
    NeurodivergenceAnswer? neurodivergenceAnswer,
    Set<Neurodivergence>? neurodivergences,
    CareStatus? status,
    CarePresentation? presentation,
    int? sinceYear,
    String? note,
    bool clearNeurodivergenceAnswer = false,
    bool clearStatus = false,
    bool clearPresentation = false,
    bool clearSinceYear = false,
    bool clearNote = false,
  }) {
    return CareContext(
      neurodivergenceAnswer: clearNeurodivergenceAnswer
          ? null
          : (neurodivergenceAnswer ?? this.neurodivergenceAnswer),
      neurodivergences: neurodivergences ?? this.neurodivergences,
      status: clearStatus ? null : (status ?? this.status),
      presentation: clearPresentation
          ? null
          : (presentation ?? this.presentation),
      sinceYear: clearSinceYear ? null : (sinceYear ?? this.sinceYear),
      note: clearNote ? null : (note ?? this.note),
    );
  }

  Map<String, dynamic> toMap() => {
    'neurodivergenceAnswer': neurodivergenceAnswer?.name,
    'neurodivergences': [for (final n in neurodivergences) n.name],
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
      neurodivergenceAnswer: NeurodivergenceAnswer.fromName(
        map['neurodivergenceAnswer'],
      ),
      neurodivergences: Neurodivergence.setFromList(map['neurodivergences']),
      status: CareStatus.fromName(map['status']),
      presentation: CarePresentation.fromName(map['presentation']),
      sinceYear: year != null && year >= minYear ? year : null,
      note: map['note'] as String?,
    );
  }
}
