/// Resposta à pergunta "Você tem alguma neurodivergência?". O Lumen só guarda
/// o que a pessoa conta: não infere, não sugere e não diagnostica.
enum NeurodivergenceAnswer {
  yes,

  /// Suspeita ou investigação em curso, sem resposta fechada.
  unsure,
  no,
  preferNotToSay;

  /// Respostas que abrem a lista de neurodivergências.
  bool get opensList => this == yes || this == unsure;

  static NeurodivergenceAnswer? fromName(Object? value) {
    for (final v in values) {
      if (v.name == value) return v;
    }
    return null;
  }
}

/// Neurodivergências que a pessoa pode marcar, em múltipla escolha.
enum Neurodivergence {
  adhd,
  autism,
  dyslexia,
  dyscalculia,
  dyspraxia,
  tourette,
  giftedness,
  other;

  static Neurodivergence? fromName(Object? value) {
    for (final v in values) {
      if (v.name == value) return v;
    }
    return null;
  }

  /// Lê a lista salva, ignorando valores desconhecidos e repetidos, na ordem
  /// do enum.
  static Set<Neurodivergence> setFromList(Object? raw) {
    if (raw is! List) return const {};
    final found = <Neurodivergence>{};
    for (final item in raw) {
      final value = fromName(item);
      if (value != null) found.add(value);
    }
    return {
      for (final v in values)
        if (found.contains(v)) v,
    };
  }
}
